class_name OutpostAlphaMap
extends Node3D
## Mapa experimental amplo (100m x 100m) com texturas PBR procedurais (FastNoiseLite),
## 12 bases físicas de torreta, contêineres industriais, coberturas militares e navmesh Jolt.

const LAYER_WORLD_STATIC: int = 1
const LAYER_COVER: int = 2

const TERRAIN_SHADER: Shader = preload("res://assets/shaders/desert_terrain.gdshader")
const FOREST_TERRAIN_SHADER: Shader = preload("res://assets/shaders/forest_terrain.gdshader")
const FOREST_TERRAIN_MASKS_PATH := "res://assets/textures/pbr/forest_terrain_masks.png"
const HAZARD_MATERIAL: ShaderMaterial = preload("res://assets/shaders/map_hazard_metal.tres")
const WATER_SHADER: Shader = preload("res://assets/shaders/water_surface.gdshader")
const LAVA_SHADER: Shader = preload("res://assets/shaders/lava_hazard.gdshader")
const FIRE_ESCAPE_MODEL: String = "res://assets/models/environment/modular_fire_escape/modular_fire_escape_1k.gltf"
const INDUSTRIAL_PIPES_MODEL: String = "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"
const CONCRETE_BARRIER_MODEL: String = "res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
const CARGO_CRATE_MODEL: String = "res://assets/models/environment/wooden_crate_01/wooden_crate_01_1k.gltf"
const FORT_MODEL: String = "res://assets/models/environment/modular_fort_01/modular_fort_01_1k.gltf"
const FOREST_CANOPY_MODEL: String = "res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf"

const DEFAULT_PLAYER_SPAWNS: Array[Vector3] = [
	Vector3(-5.0, 0.0, -5.0),
	Vector3(5.0, 0.0, -5.0),
	Vector3(-5.0, 0.0, 5.0),
	Vector3(5.0, 0.0, 5.0),
]
var core_spawn_position: Vector3 = Vector3.ZERO
var player_spawn_points: Array[Vector3] = DEFAULT_PLAYER_SPAWNS.duplicate()
var woods: BunkerWoods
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
## Pontos táticos de barris explosivos físicos (Poly Haven Barrel_01_1k) gerenciados pelo MatchWorld.
var explosive_barrel_spawn_points: Array[Vector3] = []
## Zonas abertas para pouso orbital de Cápsulas Drop Pod (SP13) fora do miolo do CORE e bases.
var drop_pod_landing_points: Array[Vector3] = []
var exploration_salvage_points: Array[Vector3] = []
## Flag de mapa fechado (ex.: Bunker/Laboratório SP14.2) para alternar Drop Pods -> Comportas.
var is_enclosed_map: bool = false
## Raiz do teto arquitetônico de mapas fechados para recorte automático FPS <-> Isométrica (SP14.2).
var interior_roof_root: Node3D = null
var expedition_decks: Array[Rect2i] = []

@export var layout_variant: StringName = &"outpost_alpha"

var map_half_extent: float = 50.0
var player_speed_multiplier: float = 1.0
var player_dash_cd_multiplier: float = 1.0
var enemy_speed_multiplier: float = 1.0
var elevated_decks: Array[Dictionary] = []
var skybridges: Array[Dictionary] = []
var static_obstacle_rects: Array[Rect2] = []
var hazard_zones: Array[HazardZone] = []
var _walkway_edge_material: StandardMaterial3D

@onready var navigation_region: NavigationRegion3D = $NavigationRegion3D
@onready var geometry_root: Node3D = $NavigationRegion3D/GeometryRoot
@onready var world_environment: WorldEnvironment = get_node_or_null("WorldEnvironment")
@onready var _outdoor_sky: Sky = world_environment.environment.sky if world_environment != null else null
@onready var main_sun_light: DirectionalLight3D = get_node_or_null("DirectionalLight3D")
@onready var fill_light: DirectionalLight3D = get_node_or_null("FillLight3D")
@onready var _base_sun_rotation: Vector3 = main_sun_light.rotation_degrees if main_sun_light != null else Vector3.ZERO
@onready var _base_sun_shadow_reach: float = main_sun_light.directional_shadow_max_distance if main_sun_light != null else 110.0


func _ready() -> void:
	_build_variant_geometry()
	_apply_biome_atmosphere(layout_variant)
	_configure_and_bake_navigation()


func apply_layout_variant(variant_id: StringName) -> void:
	layout_variant = variant_id
	core_spawn_position = Vector3.ZERO
	player_spawn_points.assign(DEFAULT_PLAYER_SPAWNS)
	woods = null
	interior_roof_root = null
	expedition_decks.clear()
	if geometry_root != null:
		for child: Node in geometry_root.get_children():
			geometry_root.remove_child(child)
			child.queue_free()
	hazard_zones.clear()
	_build_variant_geometry()
	_apply_biome_atmosphere(layout_variant)
	_configure_and_bake_navigation()


func set_interior_roof_visible(show_roof: bool) -> void:
	if interior_roof_root != null and is_instance_valid(interior_roof_root):
		interior_roof_root.visible = show_roof
	if is_inside_tree():
		for roof_node: Node in get_tree().get_nodes_in_group(&"interior_roof_cutaway"):
			var r3d := roof_node as Node3D
			if r3d != null and is_instance_valid(r3d):
				r3d.visible = show_roof


func _build_variant_geometry() -> void:
	exploration_salvage_points.clear()
	core_spawn_position = Vector3.ZERO
	player_spawn_points = [
		Vector3(-4.0, 0.0, 7.0),
		Vector3(4.0, 0.0, 7.0),
		Vector3(-4.0, 0.0, -7.0),
		Vector3(4.0, 0.0, -7.0),
	]
	match layout_variant:
		&"canyon_depot":
			_build_canyon_depot_geometry()
		&"coastal_rig":
			CoastalLakeReworkBuilder.build(self)
		&"dense_forest":
			_build_dense_forest_geometry()
		&"lava_caldera":
			_build_lava_caldera_geometry()
		&"frontier_valley":
			FrontierValleyBuilder.build(self)
		&"subterranean_bunker":
			SubterraneanBunkerBuilder.build(self)
		CircularLaboratoryBuilder.MAP_ID:
			CircularLaboratoryBuilder.build(self)
		ExpeditionLaboratory.MAP_ID:
			ExpeditionLaboratory.build(self)
		BunkerWoods.MAP_ID:
			var scene := load("res://src/maps/bunker_woods.tscn") as PackedScene
			woods = scene.instantiate() as BunkerWoods
			geometry_root.add_child(woods)
			woods.compose(self)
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
	terrain_mat.set_shader_parameter("fortress_surface", true)
	_configure_terrain_pbr(terrain_mat, true)
	_create_ground_body(terrain_mat)

	# Muros industriais do perímetro externo
	var wall_mat: ShaderMaterial = HAZARD_MATERIAL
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
	var cover_mat: ShaderMaterial = HAZARD_MATERIAL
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

	var pad_mat_hazard: ShaderMaterial = HAZARD_MATERIAL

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

	_build_central_octagonal_plaza(terrain_mat)
	_build_fortress_flanks()
	_add_scifi_landmark_props(false)
	_add_outpost_architectural_details()
	_build_outer_landscape(false)
	_add_fortress_embers()


func _build_fortress_flanks() -> void:
	var flank_size := Vector2(4.8, 4.8)
	var height: float = 2.25
	var ramp_run: float = 5.2
	var ramp_width: float = 3.2
	var ramp_depth: float = 0.34
	var half_span: float = flank_size.y * 0.5
	var slope_length: float = Vector2(ramp_run, height).length()
	var pitch: float = atan2(height, ramp_run)
	var show_models: bool = not DisplayServer.get_name().to_lower().contains("headless")
	var escape_kit: Node3D = null
	var pipe_mesh: Mesh = null
	var pier_material: StandardMaterial3D = null
	var steel_material: StandardMaterial3D = null
	if show_models:
		escape_kit = (load(FIRE_ESCAPE_MODEL) as PackedScene).instantiate() as Node3D
		var pipe_kit := (load(INDUSTRIAL_PIPES_MODEL) as PackedScene).instantiate() as Node3D
		var pipe_segment := pipe_kit.get_node("modular_industrial_pipes_01_pipe02") as MeshInstance3D
		pipe_mesh = pipe_segment.mesh
		pipe_kit.free()
		pier_material = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/brushed_concrete_03", "brushed_concrete_03",
			Color(0.49, 0.53, 0.56), 0.0, 0.88, Vector3.ONE * 0.45
		)
		steel_material = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/blue_metal_plate", "blue_metal_plate",
			Color(0.42, 0.45, 0.49), 0.4, 0.83, Vector3.ONE * 0.65
		)
		steel_material.roughness_texture = null
		steel_material.normal_scale = 0.55

	for side: float in [-1.0, 1.0]:
		var flank := Node3D.new()
		flank.name = "FortressFlankNW" if side < 0.0 else "FortressFlankSE"
		flank.position = Vector3(14.0 * side, 0.0, 14.0 * side)
		flank.rotation.y = 0.0 if side < 0.0 else PI
		geometry_root.add_child(flank)

		var deck := _add_fortress_collider(
			flank, "Deck", Vector3.UP * (height * 0.5),
			Vector3(flank_size.x, height, flank_size.y)
		)
		var ramp_top_center := Vector3(0.0, height * 0.5, half_span + ramp_run * 0.5)
		var ramp_normal := Vector3(0.0, cos(pitch), sin(pitch))
		var ramp := _add_fortress_collider(
			flank, "Ramp", ramp_top_center - ramp_normal * ramp_depth * 0.5,
			Vector3(ramp_width, ramp_depth, slope_length + 0.08), LAYER_WORLD_STATIC, pitch
		)
		var cover := _add_fortress_collider(
			flank, "Parapet", Vector3(0.0, height + 0.54, -half_span + 0.33),
			Vector3(4.5, 1.08, 0.62), LAYER_COVER
		)
		for edge: float in [-1.0, 1.0]:
			var rail := _add_fortress_collider(
				flank, "WestRail" if edge < 0.0 else "EastRail",
				Vector3(edge * (half_span - 0.16), height + 0.47, 0.10),
				Vector3(0.32, 0.94, 4.35), LAYER_COVER
			)
			if show_models:
				_place_fortress_mesh(rail, escape_kit, "modular_fire_escape_railing_middle",
					Vector3(4.35, 0.94, 0.32), Vector3.UP * 0.47, edge * PI * 0.5)

		# A grade de construção recebe só a projeção dos volumes que ocupam o térreo.
		var deck_xz := Vector2(flank.position.x, flank.position.z)
		var ramp_xz := Vector2(ramp.global_position.x, ramp.global_position.z)
		var ramp_footprint := Vector2(ramp_width, ramp_run + 0.23)
		static_obstacle_rects.append(Rect2(deck_xz - flank_size * 0.5, flank_size))
		static_obstacle_rects.append(Rect2(ramp_xz - ramp_footprint * 0.5, ramp_footprint))
		elevated_decks.append({"center": flank.position + Vector3.UP * height, "size": flank_size, "height": height})

		if not show_models:
			continue
		_add_fortress_surface(deck, Vector3(4.56, height - 0.24, 4.56), -0.12, pier_material)
		# Chapas contínuas sob as grades eliminam os vãos do módulo de escada.
		_add_fortress_surface(deck, Vector3(4.8, 0.18, 4.8), height * 0.5 - 0.13, steel_material)
		_add_fortress_surface(ramp, Vector3(ramp_width, 0.17, slope_length + 0.06),
			ramp_depth * 0.5 - 0.13, steel_material)
		_add_walkway_edges(deck, flank_size.x, flank_size.y, height * 0.5 + 0.018)
		_add_walkway_edges(ramp, ramp_width, slope_length, ramp_depth * 0.5 + 0.018)
		for row: float in [-1.0, 0.0, 1.0]:
			_place_fortress_mesh(deck, escape_kit, "modular_fire_escape_platform_middle",
				Vector3(4.8, 0.36, 1.6), Vector3(0.0, height * 0.5, row * 1.6))
		for edge: float in [-1.0, 1.0]:
			_place_fortress_mesh(ramp, escape_kit, "modular_fire_escape_platform_middle",
				Vector3(slope_length + 0.06, ramp_depth, ramp_width * 0.5),
				Vector3(edge * ramp_width * 0.25, ramp_depth * 0.5, 0.0), PI * 0.5)
			for section: float in [-1.0, 1.0]:
				var pipe := MeshInstance3D.new()
				pipe.mesh = pipe_mesh
				pipe.rotation.x = PI * 0.5
				pipe.scale = Vector3(1.6, 1.06, 1.6)
				pipe.position = Vector3(edge * 2.23, -0.38, section * 1.035)
				deck.add_child(pipe)
		AssetSwapHelper.attach_fitted_model(cover, CONCRETE_BARRIER_MODEL,
			Vector3(4.5, 1.08, 0.62), false, 0.0, -0.54)

	if show_models:
		escape_kit.free()


func _add_fortress_collider(
	parent: Node3D, node_name: String, center: Vector3, size: Vector3,
	layer: int = LAYER_WORLD_STATIC, pitch: float = 0.0
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = center
	body.rotation.x = pitch
	body.collision_layer = 1 << (layer - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")
	var collision := CollisionShape3D.new()
	collision.name = "Shape"
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	parent.add_child(body)
	return body


func _add_fortress_surface(parent: Node3D, size: Vector3, elevation: float, material: Material) -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.material_override = material
	mesh.position.y = elevation
	parent.add_child(mesh)


func _place_fortress_mesh(
	parent: Node3D, kit: Node3D, model_name: String, size: Vector3, top: Vector3, yaw: float = 0.0
) -> void:
	var source := kit.get_node(model_name) as MeshInstance3D
	var mesh := MeshInstance3D.new()
	mesh.mesh = source.mesh
	var bounds: AABB = mesh.get_aabb()
	mesh.scale = size / bounds.size
	mesh.rotation.y = yaw
	var anchor := Vector3(bounds.get_center().x, bounds.end.y, bounds.get_center().z)
	mesh.position = top - (anchor * mesh.scale).rotated(Vector3.UP, yaw)
	parent.add_child(mesh)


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
		Vector3(-30.0, 0.0, -16.0),
		Vector3(30.0, 0.0, -16.0),
		Vector3(-30.0, 0.0, 16.0),
		Vector3(30.0, 0.0, 16.0),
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

	var wall_mat: ShaderMaterial = HAZARD_MATERIAL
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

	var cover_mat: ShaderMaterial = HAZARD_MATERIAL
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
	var pad_mat_hazard: ShaderMaterial = HAZARD_MATERIAL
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
	_add_biome_drift(Vector3(0.0, 2.4, -28.0), Color(0.74, 0.43, 0.26, 0.22), 0.24)
	_add_biome_drift(Vector3(0.0, 2.4, 28.0), Color(0.74, 0.43, 0.26, 0.22), 0.24)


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

	# Pilares industriais de sustentacao nos 4 cantos com colisão física real
	var hx: float = deck_size.x * 0.5 - 0.55
	var hz: float = deck_size.y * 0.5 - 0.55
	var col_h: float = maxf(0.5, deck_height - slab_thickness)
	for c_i: int in range(4):
		var corner: Vector3 = [Vector3(-hx, 0.0, -hz), Vector3(hx, 0.0, -hz), Vector3(-hx, 0.0, hz), Vector3(hx, 0.0, hz)][c_i]
		_create_static_prop_body(
			deck_root,
			"DeckColumn_%d" % c_i,
			corner,
			Vector3(0.82, col_h, 0.82),
			0.0,
			LAYER_WORLD_STATIC,
			"res://assets/models/environment/Column_1.glb",
			Vector3(0.95, col_h, 0.95),
			false,
			false
		)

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
			_add_walkway_edges(ramp_body, ramp_width, slope_len, 0.218)

		ramp_pivot.add_child(ramp_body)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		_add_walkway_edges(slab_body, deck_size.x, deck_size.y, slab_thickness * 0.5 + 0.018)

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
	var outer_side: float = signf(ground_center.z)
	var crate_size := Vector3(2.15, 1.08, 1.05)
	var crate := _add_fortress_collider(deck_root, "CargoCover",
		Vector3(signf(ground_center.x) * 1.2, deck_height + crate_size.y * 0.5, outer_side * 3.45),
		crate_size, LAYER_COVER)
	AssetSwapHelper.attach_fitted_model(crate, CARGO_CRATE_MODEL, crate_size, false, 0.0, -crate_size.y * 0.5)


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


func _create_static_prop_body(
	parent_node: Node3D,
	node_name: String,
	ground_pos: Vector3,
	col_size: Vector3,
	yaw: float,
	layer: int,
	model_path: String,
	fit_size: Vector3,
	uniform_scale: bool = true,
	register_nav_rect: bool = true
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = Vector3(ground_pos.x, ground_pos.y + col_size.y * 0.5, ground_pos.z)
	body.rotation.y = yaw
	body.collision_layer = 1 << (layer - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")
	body.add_to_group(&"map_solid_prop")

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = col_size
	col.shape = shape
	body.add_child(col)
	parent_node.add_child(body)

	if register_nav_rect:
		var abs_c: float = absf(cos(yaw))
		var abs_s: float = absf(sin(yaw))
		var rot_w: float = col_size.x * abs_c + col_size.z * abs_s
		var rot_d: float = col_size.x * abs_s + col_size.z * abs_c
		static_obstacle_rects.append(Rect2(ground_pos.x - rot_w * 0.5, ground_pos.z - rot_d * 0.5, rot_w, rot_d))

	if not DisplayServer.get_name().to_lower().contains("headless") and not model_path.is_empty():
		AssetSwapHelper.attach_fitted_model(body, model_path, fit_size, uniform_scale, 0.0, -col_size.y * 0.5)
	return body


func _add_outpost_architectural_details() -> void:
	var detail_root := Node3D.new()
	detail_root.name = "OutpostArchitecturalDetails"
	geometry_root.add_child(detail_root)

	# Módulos geradores e tubulações industriais com física real nos cantos externos
	var edge_off: float = map_half_extent - 1.2
	var pipe_idx: int = 0
	for pipe_d: Dictionary in [
		{"pos": Vector3(-16.0, 0.0, -edge_off), "yaw": 0.0},
		{"pos": Vector3(16.0, 0.0, edge_off), "yaw": PI},
		{"pos": Vector3(-edge_off, 0.0, 16.0), "yaw": PI * 0.5},
		{"pos": Vector3(edge_off, 0.0, -16.0), "yaw": -PI * 0.5},
	]:
		_create_static_prop_body(
			detail_root,
			"IndustrialPipeRack_%d" % pipe_idx,
			pipe_d["pos"],
			Vector3(6.4, 1.75, 1.45),
			float(pipe_d["yaw"]),
			LAYER_COVER,
			"res://assets/models/environment/Pipes.glb",
			Vector3(6.8, 1.8, 1.6),
			false,
			false
		)
		pipe_idx += 1

	var ext_c: float = map_half_extent - 5.5
	var gen_idx: int = 0
	for g_d: Dictionary in [
		{"pos": Vector3(-ext_c, 0.0, -ext_c), "yaw": 0.78},
		{"pos": Vector3(ext_c, 0.0, ext_c), "yaw": -2.35},
	]:
		_create_static_prop_body(
			detail_root,
			"CornerGenerator_%d" % gen_idx,
			g_d["pos"],
			Vector3(3.0, 2.35, 3.0),
			float(g_d["yaw"]),
			LAYER_WORLD_STATIC,
			"res://assets/models/environment/machine_generatorLarge.glb",
			Vector3(3.2, 2.4, 3.2),
			true,
			true
		)
		gen_idx += 1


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
		var cmat: Material = mat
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


func _configure_terrain_pbr(terrain_mat: ShaderMaterial, fortress: bool = false) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var s_diff := load("res://assets/textures/pbr/aerial_sand/aerial_sand_diff_1k.jpg") as Texture2D
	var s_nor := load("res://assets/textures/pbr/aerial_sand/aerial_sand_nor_gl_1k.jpg") as Texture2D
	var s_rough := load("res://assets/textures/pbr/aerial_sand/aerial_sand_rough_1k.jpg") as Texture2D
	var m_diff := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_diff_1k.jpg") as Texture2D
	var m_nor := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_nor_gl_1k.jpg") as Texture2D
	var m_rough := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_rough_1k.jpg") as Texture2D
	var road_texture: String = "brushed_concrete_03" if fortress else "asphalt_track"
	var road_path: String = "res://assets/textures/pbr/%s/%s" % [road_texture, road_texture]
	var r_diff := load(road_path + "_diff_1k.jpg") as Texture2D
	var r_nor := load(road_path + "_nor_gl_1k.jpg") as Texture2D
	var r_rough := load(road_path + "_rough_1k.jpg") as Texture2D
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


func _add_walkway_edges(parent: Node3D, width: float, run: float, elevation: float) -> void:
	if _walkway_edge_material == null:
		_walkway_edge_material = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/metal_plate_02", "metal_plate_02",
			Color(0.73, 0.54, 0.31), 0.28, 0.66, Vector3.ONE * 1.64
		)
		_walkway_edge_material.normal_scale = 0.52
	var strip := BoxMesh.new()
	strip.size = Vector3(0.15, 0.026, run - 0.12)
	for side: float in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()
		edge.name = "WalkwayEdgeWest" if side < 0.0 else "WalkwayEdgeEast"
		edge.mesh = strip
		edge.material_override = _walkway_edge_material
		edge.position = Vector3(side * (width * 0.5 - 0.16), elevation, 0.0)
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(edge)


func _build_central_octagonal_plaza(fortress_material: ShaderMaterial = null) -> void:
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
	var deck_grate_mat: StandardMaterial3D
	if fortress_material != null:
		steel_frame_mat.roughness = 0.76
		steel_frame_mat.roughness_texture = null
		steel_frame_mat.normal_scale = 0.65
		deck_grate_mat = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/blue_metal_plate", "blue_metal_plate",
			Color(0.68, 0.72, 0.76), 0.42, 0.85, Vector3.ONE * 0.64
		)
		deck_grate_mat.roughness_texture = null
		deck_grate_mat.normal_scale = 0.58
	else:
		deck_grate_mat = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/asphalt_track", "asphalt_track",
			Color(0.32, 0.35, 0.39), 0.45, 0.46, Vector3(0.45, 0.45, 0.45)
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
	oct_base.material_override = fortress_material if fortress_material != null else plaza_mat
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
		_add_walkway_edges(br_holder, deck_mesh.size.x, deck_mesh.size.z, 0.074)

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


func _add_fortress_embers() -> void:
	_add_biome_drift(Vector3(-27.0, 1.8, -31.0), Color(1.0, 0.55, 0.28, 0.46), 0.115)
	_add_biome_drift(Vector3(27.0, 1.8, 31.0), Color(0.68, 0.68, 0.72, 0.30), 0.19)


func _add_biome_drift(center: Vector3, tint: Color, mote_size: float, rising: bool = false) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var feather := Gradient.new()
	feather.colors = PackedColorArray([Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)])
	var sprite := GradientTexture2D.new()
	sprite.gradient = feather
	sprite.fill = GradientTexture2D.FILL_RADIAL
	sprite.fill_from = Vector2(0.5, 0.5)
	sprite.fill_to = Vector2(1.0, 0.5)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = sprite
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.22, 0.66, 1.0])
	fade.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0), Color.WHITE, Color.WHITE, Color(1.0, 1.0, 1.0, 0.0)
	])
	var air := CPUParticles3D.new()
	air.name = "AmbientParticles"
	air.position = center
	air.amount = 34
	air.lifetime = 9.0
	air.preprocess = 9.0
	air.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	air.emission_box_extents = Vector3(14.0, 1.5, 9.0)
	air.direction = Vector3.UP if rising else Vector3(0.76, 0.28, -0.36).normalized()
	air.spread = 24.0
	air.gravity = Vector3.ZERO
	air.initial_velocity_min = 0.28
	air.initial_velocity_max = 1.0
	air.scale_amount_min = 0.42
	air.scale_amount_max = 1.0
	air.color = tint
	air.color_ramp = fade
	var mote := QuadMesh.new()
	mote.size = Vector2.ONE * mote_size
	mote.material = material
	air.mesh = mote
	geometry_root.add_child(air, true)


func _add_scifi_landmark_props(is_canyon: bool) -> void:
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	# Nave cargueiro com colisão física real nos setores externos (sem bloquear rotas)
	var ship_off: float = 51.0 if is_canyon else 41.0
	var ship_positions: Array[Dictionary] = [
		{"pos": Vector3(-ship_off, 0.0, -ship_off + 1.0), "yaw": 0.65},
		{"pos": Vector3(ship_off, 0.0, ship_off - 1.0), "yaw": -2.45},
	]
	var ship_i: int = 0
	for sp: Dictionary in ship_positions:
		_create_static_prop_body(
			geometry_root,
			"DropshipProp_%d" % ship_i,
			sp["pos"],
			Vector3(7.4, 2.7, 7.4),
			float(sp["yaw"]),
			LAYER_WORLD_STATIC,
			"res://assets/models/environment/dropship_challenger.glb",
			Vector3(8.2, 2.8, 8.2),
			true,
			true
		)
		ship_i += 1

	# 4 Torres de refletores industriais com colisão física ajustada à base
	var flood_spots: Array[Dictionary] = [
		{"pos": Vector3(-12.5, 0.0, -12.5), "look": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(12.5, 0.0, -12.5), "look": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(-12.5, 0.0, 12.5), "look": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(12.5, 0.0, 12.5), "look": Vector3(0.0, 0.0, 0.0)},
	]
	var is_fortress: bool = layout_variant == &"outpost_alpha"
	if is_fortress:
		flood_spots[0] = {"pos": Vector3(-18.2, 0.0, -13.4), "look": Vector3(-13.7, 1.2, -11.9)}
		flood_spots[3] = {"pos": Vector3(18.2, 0.0, 13.4), "look": Vector3(13.7, 1.2, 11.9)}
	var flood_i: int = 0
	for fs: Dictionary in flood_spots:
		var f_pos: Vector3 = fs["pos"]
		var f_look: Vector3 = fs["look"]
		var to_target: Vector3 = f_look - f_pos
		var yaw: float = atan2(to_target.x, to_target.z)
		var f_body: StaticBody3D = _create_static_prop_body(
			geometry_root,
			"FloodLightTower_%d" % flood_i,
			f_pos,
			Vector3(1.15, 4.2, 0.95),
			yaw,
			LAYER_COVER,
			"res://assets/models/environment/flood_lights/flood_lights_1k.gltf",
			Vector3(2.2, 4.4, 1.4),
			true,
			false
		)
		if not is_headless:
			var spot := SpotLight3D.new()
			spot.position = Vector3(0.0, 2.0, 0.0)
			spot.light_color = Color(1.0, 0.83, 0.63) if is_fortress else Color(1.0, 0.72, 0.36)
			spot.light_energy = 2.15 if is_fortress else 2.8
			spot.spot_range = 20.0
			spot.spot_angle = 44.0
			spot.shadow_enabled = false
			f_body.add_child(spot)
			spot.look_at(f_look + Vector3(0.0, 0.2, 0.0), Vector3.UP)
		flood_i += 1

	# Afloramentos rasos marcam o terreno junto aos setores de impacto.
	if not is_headless:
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
				"res://assets/models/nature/rock_07/rock_07_1k.gltf",
				Vector3(1.3, 0.40, 1.0),
				false,
				randf_range(0.0, TAU),
				0.0
			)
			if cr_m != null:
				AssetSwapHelper.apply_rim_or_tint_to_meshes(cr_m, Color(0.28, 0.28, 0.30), 0.0)

	# Pontos de spawn dos barris explosivos reais (SP12.2 — física + explosão em cadeia)
	_populate_explosive_barrel_points(is_canyon)
	_populate_drop_pod_points(is_canyon)


func _populate_drop_pod_points(is_canyon: bool) -> void:
	is_enclosed_map = false
	if is_canyon:
		drop_pod_landing_points = [
			Vector3(-26.0, 0.0, -34.0),
			Vector3(26.0, 0.0, 34.0),
			Vector3(-34.0, 0.0, 26.0),
			Vector3(34.0, 0.0, -26.0),
		]
	else:
		drop_pod_landing_points = [
			Vector3(-22.0, 0.0, -30.0),
			Vector3(22.0, 0.0, 30.0),
			Vector3(-30.0, 0.0, 22.0),
			Vector3(30.0, 0.0, -22.0),
		]


func _populate_explosive_barrel_points(is_canyon: bool) -> void:
	if is_canyon:
		explosive_barrel_spawn_points = [
			Vector3(-11.5, 0.0, -28.0),
			Vector3(-12.9, 0.0, -28.4),
			Vector3(11.5, 0.0, 28.0),
			Vector3(12.9, 0.0, 28.4),
			Vector3(-28.0, 0.0, 11.5),
			Vector3(28.0, 0.0, -11.5),
			Vector3(-37.0, 0.0, -34.0),
			Vector3(37.0, 0.0, 34.0),
		]
	elif layout_variant == &"coastal_rig":
		explosive_barrel_spawn_points = [
			Vector3(-25.0, 0.0, -24.2),
			Vector3(-23.6, 0.0, -24.2),
			Vector3(25.0, 0.0, 24.2),
			Vector3(23.6, 0.0, 24.2),
			Vector3(-11.5, 0.0, -24.5),
			Vector3(11.5, 0.0, 24.5),
			Vector3(-36.5, 0.0, 33.5),
			Vector3(36.5, 0.0, -33.5),
		]
	else:
		explosive_barrel_spawn_points = [
			Vector3(-11.5, 0.0, -25.0),
			Vector3(-12.9, 0.0, -25.4),
			Vector3(11.5, 0.0, 25.0),
			Vector3(12.9, 0.0, 25.4),
			Vector3(-25.5, 0.0, 11.5),
			Vector3(25.5, 0.0, -11.5),
			Vector3(-37.0, 0.0, -34.0),
			Vector3(37.0, 0.0, 34.0),
		]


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
		var min_h: float = 20.0 if ring_idx == 0 else 38.0
		var max_h: float = 30.0 if ring_idx == 0 else 64.0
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
			AssetSwapHelper.apply_rim_or_tint_to_meshes(model, Color(0.58, 0.61, 0.65))
			for node: Node in model.find_children("*", "MeshInstance3D", true, false):
				var concrete := (node as MeshInstance3D).material_override as StandardMaterial3D
				if concrete != null:
					concrete.roughness = 0.87
					concrete.metallic = 0.0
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
	holder.name = "SpawnPortalEntry_%d_%d" % [roundi(pos.x), roundi(pos.z)]
	holder.position = Vector3(pos.x, 0.0, pos.z)
	var outward := Vector3(pos.x, 0.0, pos.z)
	if outward.length_squared() > 0.01:
		outward = outward.normalized()
	else:
		outward = Vector3.FORWARD
	var yaw: float = atan2(-outward.x, -outward.z)
	holder.rotation.y = yaw
	holder.add_to_group(&"spawn_portal_entries")

	# Grade tática rente ao solo na saída da comporta (sem anel grosso de torus e sem bloquear NavMesh)
	var threshold := MeshInstance3D.new()
	var th_m := BoxMesh.new()
	th_m.size = Vector3(4.5, 0.04, 2.2)
	threshold.mesh = th_m
	threshold.position = Vector3(0.0, 0.02, -0.75)
	var pit_mat := StandardMaterial3D.new()
	pit_mat.albedo_color = Color(0.07, 0.075, 0.085)
	pit_mat.roughness = 0.82
	pit_mat.metallic = 0.45
	threshold.material_override = pit_mat
	holder.add_child(threshold)

	# Portal/boca de túnel blindado PBR realista recuado atrás do ponto de spawn (nunca obstrui NavMesh)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var frame_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/brushed_concrete_03",
			"brushed_concrete_03",
			Color(0.24, 0.25, 0.28),
			0.28,
			0.74,
			Vector3(0.45, 0.45, 0.45)
		)
		var steel_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
			"res://assets/textures/pbr/metal_plate_02",
			"metal_plate_02",
			Color(0.17, 0.19, 0.22),
			0.82,
			0.36,
			Vector3(0.8, 0.8, 0.8)
		)
		var cavity_mat := StandardMaterial3D.new()
		cavity_mat.albedo_color = Color(0.025, 0.026, 0.032)
		cavity_mat.roughness = 0.96
		cavity_mat.metallic = 0.12

		var arch_root := Node3D.new()
		arch_root.name = "BreachTunnelArch"
		arch_root.position = Vector3(0.0, 0.0, -2.55)
		holder.add_child(arch_root)

		# Cavidade escura do túnel + parede blindada de fundo (elimina vazamento de céu através do arco)
		var back_wall := MeshInstance3D.new()
		back_wall.mesh = BoxMesh.new()
		(back_wall.mesh as BoxMesh).size = Vector3(4.9, 3.35, 0.35)
		back_wall.position = Vector3(0.0, 1.67, -1.65)
		back_wall.material_override = cavity_mat
		arch_root.add_child(back_wall)

		var ceiling := MeshInstance3D.new()
		ceiling.mesh = BoxMesh.new()
		(ceiling.mesh as BoxMesh).size = Vector3(5.6, 0.42, 2.25)
		ceiling.position = Vector3(0.0, 3.42, -0.65)
		ceiling.material_override = frame_mat
		arch_root.add_child(ceiling)

		# Comporta hidráulica parcialmente erguida no topo da boca do túnel
		var shutter := MeshInstance3D.new()
		shutter.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(4.45, 0.92, 0.28), 0.05)
		shutter.position = Vector3(0.0, 2.74, -0.22)
		shutter.material_override = steel_mat
		arch_root.add_child(shutter)

		var pillar_m: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(1.05, 3.55, 2.15), 0.12)
		var buttress_m: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(0.62, 2.55, 1.45), 0.09)
		for side_s: float in [-1.0, 1.0]:
			var pil := MeshInstance3D.new()
			pil.mesh = pillar_m
			pil.position = Vector3(side_s * 2.65, 1.77, -0.45)
			pil.material_override = frame_mat
			arch_root.add_child(pil)

			var butt := MeshInstance3D.new()
			butt.mesh = buttress_m
			butt.position = Vector3(side_s * 3.25, 1.18, -0.55)
			butt.rotation.z = side_s * 0.16
			butt.material_override = steel_mat
			arch_root.add_child(butt)

			# Rochas/detritos PBR realistas flanqueando e integrando a boca do túnel ao terreno
			var rock_h := Node3D.new()
			rock_h.position = Vector3(side_s * 3.95, 0.0, 0.15)
			arch_root.add_child(rock_h)
			AssetSwapHelper.attach_fitted_model(
				rock_h,
				"res://assets/models/nature/rock_07/rock_07_1k.gltf",
				Vector3(2.4, 1.85, 2.2),
				true,
				side_s * 0.8,
				0.0
			)

		var lintel := MeshInstance3D.new()
		lintel.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(6.8, 0.92, 2.35), 0.14)
		lintel.position = Vector3(0.0, 3.72, -0.45)
		lintel.material_override = steel_mat
		arch_root.add_child(lintel)

		# Faixas luminosas discretas de alerta embutidas sob a viga (sem OmniLight3D)
		for side_s: float in [-1.0, 1.0]:
			var beacon_lamp := MeshInstance3D.new()
			beacon_lamp.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(1.15, 0.10, 0.14), 0.025)
			beacon_lamp.position = Vector3(side_s * 1.45, 3.36, 0.68)
			beacon_lamp.material_override = ring_mat
			arch_root.add_child(beacon_lamp)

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
	var pad_mat_hazard: ShaderMaterial = HAZARD_MATERIAL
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
		env.background_mode = Environment.BG_SKY
		env.sky = _outdoor_sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_sky_contribution = 1.0
		env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		env.fog_enabled = true
		env.background_energy_multiplier = 0.57 if variant_id == &"outpost_alpha" else 1.0
		env.glow_intensity = 0.27
		env.glow_bloom = 0.09
		env.glow_hdr_threshold = 1.23
		env.ssao_intensity = 1.35
		match variant_id:
			&"coastal_rig":
				env.ambient_light_color = Color(0.56, 0.78, 0.92)
				env.ambient_light_energy = 0.62
				env.fog_light_color = Color(0.14, 0.34, 0.48)
				env.fog_density = 0.0060
				env.tonemap_exposure = 1.03
			BunkerWoods.MAP_ID:
				var sky_material := ProceduralSkyMaterial.new()
				sky_material.sky_top_color = Color(0.22, 0.32, 0.41)
				sky_material.sky_horizon_color = Color(0.70, 0.74, 0.68)
				sky_material.ground_horizon_color = Color(0.38, 0.44, 0.36)
				sky_material.ground_bottom_color = Color(0.10, 0.15, 0.10)
				var woods_sky := Sky.new()
				woods_sky.sky_material = sky_material
				env.sky = woods_sky
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				env.ambient_light_sky_contribution = 0.0
				env.ambient_light_color = Color(0.63, 0.70, 0.64)
				env.ambient_light_energy = 0.33
				env.fog_light_color = Color(0.52, 0.59, 0.53)
				env.fog_density = 0.0029
				env.background_energy_multiplier = 0.77
				env.tonemap_exposure = 1.05
			&"dense_forest":
				env.ambient_light_color = Color(0.45, 0.66, 0.50)
				env.ambient_light_energy = 0.33
				env.fog_light_color = Color(0.08, 0.18, 0.12)
				env.fog_density = 0.0046
				env.tonemap_exposure = 0.91
				env.background_energy_multiplier = 0.76
			&"canyon_depot":
				env.ambient_light_color = Color(0.76, 0.58, 0.44)
				env.ambient_light_energy = 0.55
				env.fog_light_color = Color(0.22, 0.15, 0.12)
				env.fog_density = 0.0050
				env.tonemap_exposure = 1.08
			&"lava_caldera":
				env.ambient_light_color = Color(0.72, 0.32, 0.20)
				env.ambient_light_energy = 0.48
				env.fog_light_color = Color(0.24, 0.08, 0.05)
				env.fog_density = 0.0058
				env.tonemap_exposure = 1.06
			&"outpost_alpha":
				env.ambient_light_color = Color(0.47, 0.55, 0.69)
				env.ambient_light_energy = 0.45
				env.fog_light_color = Color(0.17, 0.18, 0.24)
				env.fog_density = 0.0046
				env.tonemap_exposure = 0.99
			&"frontier_valley":
				env.ambient_light_color = Color(0.74, 0.64, 0.52)
				env.ambient_light_energy = 0.56
				env.fog_light_color = Color(0.26, 0.22, 0.18)
				env.fog_density = 0.0038
				env.tonemap_exposure = 1.04
				env.background_energy_multiplier = 0.92
			CircularLaboratoryBuilder.MAP_ID, ExpeditionLaboratory.MAP_ID:
				env.background_mode = Environment.BG_COLOR
				env.background_color = Color(0.055, 0.082, 0.105)
				env.background_energy_multiplier = 1.0
				env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
				env.ambient_light_sky_contribution = 0.0
				env.ambient_light_color = Color(0.74, 0.81, 0.90)
				env.ambient_light_energy = 0.46 if variant_id == ExpeditionLaboratory.MAP_ID else 0.64
				env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
				env.sky = CircularLaboratoryBuilder.build_reflection_sky(_outdoor_sky)
				env.fog_enabled = false
				env.tonemap_exposure = 1.12
				env.ssao_intensity = 0.83
			&"subterranean_bunker":
				env.ambient_light_color = Color(0.56, 0.68, 0.82)
				env.ambient_light_energy = 0.88
				env.fog_light_color = Color(0.09, 0.14, 0.20)
				env.fog_density = 0.0044
				env.tonemap_exposure = 1.08
				env.background_energy_multiplier = 0.34
			_:
				env.ambient_light_color = Color(0.40, 0.49, 0.64)
				env.ambient_light_energy = 0.42
				env.fog_light_color = Color(0.13, 0.15, 0.20)
				env.fog_density = 0.0052
				env.tonemap_exposure = 1.06

	if main_sun_light != null:
		main_sun_light.rotation_degrees = _base_sun_rotation
		main_sun_light.directional_shadow_max_distance = _base_sun_shadow_reach
		main_sun_light.shadow_enabled = variant_id not in [CircularLaboratoryBuilder.MAP_ID, ExpeditionLaboratory.MAP_ID]
		match variant_id:
			&"coastal_rig":
				main_sun_light.light_color = Color(0.95, 0.98, 1.0)
				main_sun_light.light_energy = 1.37
			BunkerWoods.MAP_ID:
				main_sun_light.light_color = Color(1.0, 0.92, 0.73)
				main_sun_light.light_energy = 1.42
				main_sun_light.rotation_degrees = Vector3(-41.0, 49.0, 0.0)
				main_sun_light.directional_shadow_max_distance = 55.0
			&"dense_forest":
				main_sun_light.light_color = Color(0.84, 0.96, 0.78)
				main_sun_light.light_energy = 1.16
			&"canyon_depot":
				main_sun_light.light_color = Color(1.0, 0.76, 0.54)
				main_sun_light.light_energy = 1.62
			&"lava_caldera":
				main_sun_light.light_color = Color(1.0, 0.64, 0.36)
				main_sun_light.light_energy = 1.55
			&"outpost_alpha":
				main_sun_light.light_color = Color(1.0, 0.79, 0.56)
				main_sun_light.light_energy = 1.26
			&"frontier_valley":
				main_sun_light.light_color = Color(1.0, 0.84, 0.64)
				main_sun_light.light_energy = 1.54
			CircularLaboratoryBuilder.MAP_ID, ExpeditionLaboratory.MAP_ID:
				main_sun_light.light_color = Color(0.90, 0.93, 0.99)
				main_sun_light.light_energy = 0.15 if variant_id == ExpeditionLaboratory.MAP_ID else 0.38
			&"subterranean_bunker":
				main_sun_light.light_color = Color(0.86, 0.93, 1.0)
				main_sun_light.light_energy = 1.28
			_:
				main_sun_light.light_color = Color(1.0, 0.76, 0.50)
				main_sun_light.light_energy = 1.95

	if fill_light != null:
		match variant_id:
			&"coastal_rig":
				fill_light.light_color = Color(0.24, 0.68, 0.88)
				fill_light.light_energy = 0.52
			BunkerWoods.MAP_ID:
				fill_light.light_color = Color(0.51, 0.62, 0.55)
				fill_light.light_energy = 0.08
			&"dense_forest":
				fill_light.light_color = Color(0.24, 0.54, 0.36)
				fill_light.light_energy = 0.48
			&"lava_caldera":
				fill_light.light_color = Color(0.22, 0.54, 0.71)
				fill_light.light_energy = 0.43
			&"outpost_alpha":
				fill_light.light_color = Color(0.38, 0.52, 0.73)
				fill_light.light_energy = 0.47
			&"frontier_valley":
				fill_light.light_color = Color(0.42, 0.56, 0.74)
				fill_light.light_energy = 0.48
			CircularLaboratoryBuilder.MAP_ID, ExpeditionLaboratory.MAP_ID:
				fill_light.light_color = Color(0.65, 0.78, 0.89)
				fill_light.light_energy = 0.13 if variant_id == ExpeditionLaboratory.MAP_ID else 0.22
			&"subterranean_bunker":
				fill_light.light_color = Color(0.30, 0.58, 0.82)
				fill_light.light_energy = 0.58
			_:
				fill_light.light_color = Color(0.32, 0.48, 0.72)
				fill_light.light_energy = 0.42


func _create_channel_crossings(liquid_width: float, material: Material, accent: Material, volcanic: bool) -> void:
	var height: float = 1.8
	var width: float = 3.6
	var span: float = liquid_width + 1.25
	var run: float = 4.8
	var depth: float = 0.30
	var slope_length: float = Vector2(run, height).length()
	var angle: float = atan2(height, run)
	var kit: Node3D = null
	var rendered: bool = not DisplayServer.get_name().to_lower().contains("headless")
	if rendered:
		kit = (load(FIRE_ESCAPE_MODEL) as PackedScene).instantiate() as Node3D

	for sign_side: float in [-1.0, 1.0]:
		var bridge := Node3D.new()
		bridge.name = "ChannelBridgeNW" if sign_side < 0.0 else "ChannelBridgeSE"
		# O recuo oceânico preserva as células das bases interiores junto ao canal.
		bridge.position = Vector3(sign_side * 17.0, 0.0, sign_side * 17.0) if volcanic else Vector3(sign_side * 21.35, 0.0, sign_side * 20.0)
		bridge.rotation.y = PI * 0.5
		geometry_root.add_child(bridge)
		var span_size := Vector3(width, depth, span)
		var deck := _add_fortress_collider(bridge, "Span", Vector3.UP * (height - depth * 0.5), span_size)
		var footprint := Vector2(span + 2.0 * run, width)
		var center_xz := Vector2(bridge.position.x, bridge.position.z)
		static_obstacle_rects.append(Rect2(center_xz - footprint * 0.5, footprint))
		for end_side: float in [-1.0, 1.0]:
			var slope: float = end_side * angle
			var upper_center := Vector3(0.0, height * 0.5, end_side * (span + run) * 0.5)
			var normal := Vector3(0.0, cos(slope), sin(slope))
			var ramp := _add_fortress_collider(bridge, "RampWest" if end_side < 0.0 else "RampEast",
				upper_center - normal * depth * 0.5, Vector3(width, depth, slope_length + 0.10),
				LAYER_WORLD_STATIC, slope)
			var pier_size := Vector3(width, height - depth, 0.55)
			var pier := _add_fortress_collider(bridge, "PierWest" if end_side < 0.0 else "PierEast",
				Vector3(0.0, pier_size.y * 0.5, end_side * (span * 0.5 - 0.35)), pier_size)
			if rendered:
				_add_fortress_surface(ramp, Vector3(width, depth, slope_length + 0.04), 0.0, material)
				_add_walkway_edges(ramp, width, slope_length, depth * 0.5 + 0.018)
				_add_fortress_surface(pier, pier_size, 0.0, material)
				if volcanic:
					AssetSwapHelper.attach_fitted_model(pier,
						"res://assets/models/nature/moon_rock_01/moon_rock_01_1k.gltf",
						pier_size, false, 0.0, -pier_size.y * 0.5)

		for rail_side: float in [-1.0, 1.0]:
			var rail := _add_fortress_collider(bridge, "RailNorth" if rail_side < 0.0 else "RailSouth",
				Vector3(rail_side * (width * 0.5 - 0.06), height + 0.46, 0.0),
				Vector3(0.14, 0.92, span - 0.18), LAYER_COVER)
			if rendered:
				for segment: float in [-1.0, 1.0]:
					_place_fortress_mesh(rail, kit, "modular_fire_escape_railing_middle",
						Vector3(span * 0.5 - 0.10, 0.92, 0.14),
						Vector3(0.0, 0.46, segment * span * 0.25), rail_side * PI * 0.5)
				_add_fortress_surface(rail, Vector3(0.045, 0.035, span - 0.18), 0.46, accent)

		if rendered:
			_add_fortress_surface(deck, Vector3(width, depth - 0.05, span), -0.025, material)
			_add_walkway_edges(deck, width, span, depth * 0.5 + 0.018)
			for segment: float in [-1.0, 1.0]:
				for side: float in [-1.0, 1.0]:
					_place_fortress_mesh(deck, kit, "modular_fire_escape_platform_middle",
						Vector3(span * 0.5 - 0.02, depth, width * 0.5),
						Vector3(side * width * 0.25, depth * 0.5, segment * span * 0.25), PI * 0.5)
			if not volcanic:
				var line := Node3D.new()
				line.position = Vector3(-width * 0.5, -0.03, 0.0)
				deck.add_child(line)
				AssetSwapHelper.attach_fitted_model(line, INDUSTRIAL_PIPES_MODEL,
					Vector3(span * 0.62, 0.49, 0.27), false, PI * 0.5, -0.34)
	if rendered:
		kit.free()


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
		0.40,
		0.75,
		Vector3(0.18, 0.18, 0.18)
	)
	rig_ground.roughness_texture = null
	rig_ground.normal_scale = 0.63
	_create_ground_body(rig_ground, Vector3(108.0, 1.0, 108.0))

	var wall_mat: ShaderMaterial = HAZARD_MATERIAL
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
	_create_coastal_crossings(cov_accent)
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


func _create_coastal_crossings(accent: Material) -> void:
	var plated_steel := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate", "blue_metal_plate",
		Color(0.62, 0.75, 0.80), 0.52, 0.80, Vector3.ONE * 0.47
	)
	plated_steel.roughness_texture = null
	_create_channel_crossings(10.0, plated_steel, accent, false)
	# Barris explosivos da Plataforma Costeira agora são entidades físicas reais em _populate_explosive_barrel_points()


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
		forest_ground.set_shader_parameter("terrain_masks", load(FOREST_TERRAIN_MASKS_PATH))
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

	var wall_mat: ShaderMaterial = HAZARD_MATERIAL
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

	_add_forest_clearings()
	# Sub-bosque decorativo, com samambaias e arbustos fora das bases de construção.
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
		_optimize_forest_horizon(outer_f)


func _optimize_forest_horizon(horizon: Node3D) -> void:
	var batches: Dictionary = {}
	var horizon_inverse: Transform3D = horizon.global_transform.affine_inverse()
	for child: Node in horizon.get_children():
		if child is MeshInstance3D:
			continue
		var model: Node3D = child as Node3D
		var quadrant := Vector2i(int(model.position.x >= 0.0), int(model.position.z >= 0.0))
		for node: Node in child.find_children("*", "MeshInstance3D", true, false):
			var foliage := node as MeshInstance3D
			if foliage.mesh == null:
				continue
			var material: Material = foliage.material_override
			var key: Array = [quadrant, foliage.mesh.get_instance_id(), material.get_instance_id() if material != null else 0]
			if not batches.has(key):
				batches[key] = {"mesh": foliage.mesh, "material": material, "transforms": []}
			(batches[key]["transforms"] as Array).append(horizon_inverse * foliage.global_transform)
		child.queue_free()
	for data: Dictionary in batches.values():
		var transforms: Array = data["transforms"]
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = data["mesh"]
		multi.instance_count = transforms.size()
		for index: int in transforms.size():
			multi.set_instance_transform(index, transforms[index])
		var batch := MultiMeshInstance3D.new()
		batch.name = "ForestHorizonBatch"
		batch.multimesh = multi
		batch.material_override = data["material"]
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.lod_bias = 0.65
		horizon.add_child(batch, true)


func _add_forest_clearings() -> void:
	var rendered: bool = not DisplayServer.get_name().to_lower().contains("headless")
	var fort: Node3D = null
	var pine: Node3D = null
	if rendered:
		fort = (load(FORT_MODEL) as PackedScene).instantiate() as Node3D
		pine = (load(FOREST_CANOPY_MODEL) as PackedScene).instantiate() as Node3D
	for side: float in [-1.0, 1.0]:
		var clearing := Node3D.new()
		clearing.name = "ForestClearingNW" if side < 0.0 else "ForestClearingSE"
		clearing.position = Vector3(side * 14.5, 0.0, side * 22.0)
		clearing.rotation.y = PI if side > 0.0 else 0.0
		geometry_root.add_child(clearing)
		var wall_size := Vector3(1.35, 2.45, 5.7)
		var wall := _add_fortress_collider(clearing, "BunkerWall", Vector3.UP * wall_size.y * 0.5, wall_size, LAYER_COVER)
		_register_clearance_footprint(wall, wall_size)
		var wing_size := Vector3(2.55, 1.20, 0.95)
		var wing := _add_fortress_collider(clearing, "BunkerWing",
			Vector3(1.90, wing_size.y * 0.5, -2.36), wing_size, LAYER_COVER)
		_register_clearance_footprint(wing, wing_size)
		var log_size := Vector3(4.2, 0.92, 0.76)
		var trunk := _add_fortress_collider(clearing, "FallenTrunk",
			Vector3(-3.5, log_size.y * 0.5, 4.8), log_size, LAYER_COVER)
		_register_clearance_footprint(trunk, log_size)
		if rendered:
			_place_fortress_mesh(wall, fort, "modular_fort_01_wall_thick_straight_01",
				wall_size, Vector3.UP * wall_size.y * 0.5)
			_place_fortress_mesh(wing, fort, "modular_fort_01_wall_thick_end_01",
				Vector3(wing_size.z, wing_size.y, wing_size.x), Vector3.UP * wing_size.y * 0.5, PI * 0.5)
			AssetSwapHelper.attach_fitted_model(trunk,
				"res://assets/models/nature/dead_tree_trunk/dead_tree_trunk_1k.gltf", log_size,
				false, 0.0, -log_size.y * 0.5)

		for i: int in range(3):
			var local := Vector3(-3.8 - float(i % 2) * 2.7, 0.0, -5.2 + float(i) * 2.45)
			var stem_size := Vector3(0.62, 4.0, 0.62)
			var stem := _add_fortress_collider(clearing, "CanopyTrunk%d" % i,
				local + Vector3.UP * stem_size.y * 0.5, stem_size, LAYER_COVER)
			_register_clearance_footprint(stem, stem_size)
			if rendered:
				var tree_height: float = 9.5 + float(i % 2) * 1.45
				var tree_name: String = ["pine_sapling_small_a", "pine_sapling_small_b", "pine_sapling_small_c"][i]
				_place_fortress_mesh(stem, pine, tree_name,
					Vector3(4.8, tree_height, 4.8), Vector3.UP * (tree_height - stem_size.y * 0.5), float(i) * 1.4)
		_add_biome_drift(clearing.global_position + Vector3.UP * 1.6, Color(0.70, 0.79, 0.41, 0.34), 0.12)
	if rendered:
		fort.free()
		pine.free()


func _register_clearance_footprint(body: StaticBody3D, size: Vector3) -> void:
	var center := Vector2(body.global_position.x, body.global_position.z)
	var dimensions := Vector2(size.x, size.z)
	static_obstacle_rects.append(Rect2(center - dimensions * 0.5, dimensions))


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

	var wall_mat: ShaderMaterial = HAZARD_MATERIAL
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
	var thermal_steel := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02", "metal_plate_02",
		Color(0.49, 0.48, 0.49), 0.38, 0.85, Vector3.ONE * 0.54
	)
	var cold_trim := StandardMaterial3D.new()
	cold_trim.albedo_color = Color(0.10, 0.52, 0.65)
	cold_trim.emission_enabled = true
	cold_trim.emission = Color(0.08, 0.57, 0.85)
	cold_trim.emission_energy_multiplier = 0.95
	_create_channel_crossings(7.0, thermal_steel, cold_trim, true)
	_add_biome_drift(Vector3(-19.0, 2.1, 20.0), Color(0.30, 0.26, 0.26, 0.24), 0.30, true)
	_add_biome_drift(Vector3(19.0, 2.1, -20.0), Color(1.0, 0.42, 0.16, 0.38), 0.12, true)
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
	# A região lê apenas sua própria arena, inclusive quando outra fase está montada em paralelo.
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	if layout_variant in [CircularLaboratoryBuilder.MAP_ID, ExpeditionLaboratory.MAP_ID, BunkerWoods.MAP_ID]:
		var solid_geometry := StringName("MapStatic_%d" % get_instance_id())
		for body: Node in geometry_root.find_children("*", "StaticBody3D", true, false):
			if body is AnimatableBody3D or body.is_in_group(&"woods_nonwalkable_roof"):
				continue
			if layout_variant == ExpeditionLaboratory.MAP_ID and String(body.name).begins_with("Ceiling_"):
				continue
			body.add_to_group(solid_geometry)
		nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
		nav_mesh.geometry_source_group_name = solid_geometry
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
