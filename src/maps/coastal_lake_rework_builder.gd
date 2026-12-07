class_name CoastalLakeReworkBuilder
extends RefCounted
## Rework completo da fase de água (`coastal_rig` — Estação Oceânica) com mecânica obrigatória de nado:
## - Ilha Central Elevada do CORE (y = +0.25 m) cercada 360° por fosso/lago de 2,07 m de profundidade
## - WaterVolume modular com água PBR realista (`realistic_water.gdshader`)
## - 8 rampas submersas suaves (4 na ilha + 4 nas margens) para saída fluida e NavMesh 100% navegável
## - Margens elevadas táticas com coberturas PBR fotogramétricas (zero low-poly, zero OmniLight3D)

const WATER_VOLUME_SCENE: PackedScene = preload("res://src/maps/water_volume.tscn")
const REALISTIC_WATER_SHADER: Shader = preload("res://assets/shaders/realistic_water.gdshader")

const LAKE_HALF: float = 14.8
const LAKE_BOTTOM_Y: float = -2.25
const WATER_SURFACE_Y: float = -0.18
const ISLAND_HALF: float = 6.6
const ISLAND_TOP_Y: float = 0.25

const COAST_ROCK_MODEL := "res://assets/models/nature/coast_rocks_01/coast_rocks_01_1k.gltf"
const BOULDER_MODEL := "res://assets/models/nature/boulder_01/boulder_01_1k.gltf"
const ROCK09_MODEL := "res://assets/models/nature/rock_09/rock_09_1k.gltf"
const BARRIER_MODEL := "res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
const PIPES_MODEL := "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"


static func build(map: OutpostAlphaMap) -> void:
	map.static_obstacle_rects.clear()
	map.elevated_decks.clear()
	map.skybridges.clear()
	map.drop_pod_landing_points.clear()
	map.explosive_barrel_spawn_points.clear()
	map.is_enclosed_map = false
	map.map_half_extent = 52.0
	map.player_speed_multiplier = 1.04
	map.player_dash_cd_multiplier = 0.95
	map.enemy_speed_multiplier = 1.0
	map.core_spawn_position = Vector3(0.0, ISLAND_TOP_Y, 0.0)

	# Jogadores nascem nas margens externas olhando para o lago e para a Ilha Central do CORE
	map.player_spawn_points = [
		Vector3(-2.5, 0.0, 18.5),
		Vector3(2.5, 0.0, 18.5),
		Vector3(-2.5, 0.0, -18.5),
		Vector3(2.5, 0.0, -18.5),
	]
	map.enemy_spawn_points = [
		Vector3(0.0, 0.0, -44.0),
		Vector3(0.0, 0.0, 44.0),
		Vector3(-44.0, 0.0, 0.0),
		Vector3(44.0, 0.0, 0.0),
	]
	# 12 bases livres: 4 na Ilha Central do CORE (distância 6.79m > 6.5m) + 8 nas margens externas
	map.turret_pad_positions = [
		Vector3(-4.8, ISLAND_TOP_Y, -4.8),
		Vector3(4.8, ISLAND_TOP_Y, -4.8),
		Vector3(-4.8, ISLAND_TOP_Y, 4.8),
		Vector3(4.8, ISLAND_TOP_Y, 4.8),
		Vector3(-7.0, 0.0, -23.0),
		Vector3(7.0, 0.0, 23.0),
		Vector3(-21.0, 0.0, -9.0),
		Vector3(21.0, 0.0, 9.0),
		Vector3(7.0, 0.0, -35.0),
		Vector3(-7.0, 0.0, 35.0),
		Vector3(-35.0, 0.0, 7.0),
		Vector3(35.0, 0.0, -7.0),
	]
	map.supply_drop_positions = [
		Vector3(-28.0, 0.0, -12.0),
		Vector3(28.0, 0.0, -12.0),
		Vector3(-28.0, 0.0, 12.0),
		Vector3(28.0, 0.0, 12.0),
		Vector3(0.0, 0.0, -32.0),
		Vector3(0.0, 0.0, 32.0),
	]

	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")

	# Materiais PBR realistas (Poly Haven 1K)
	var mat_deck: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.46, 0.58, 0.68),
		0.38,
		0.72,
		Vector3(0.18, 0.18, 0.18)
	)
	var mat_concrete: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.54, 0.58, 0.62),
		0.08,
		0.84,
		Vector3(0.28, 0.28, 0.28)
	)
	var mat_island_steel: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.36, 0.44, 0.52),
		0.68,
		0.38,
		Vector3(0.35, 0.35, 0.35)
	)
	var mat_lakebed: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/aerial_sand",
		"aerial_sand",
		Color(0.34, 0.42, 0.44),
		0.02,
		0.92,
		Vector3(0.22, 0.22, 0.22)
	)
	var mat_rock: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/rock_06",
		"rock_06",
		Color(0.52, 0.58, 0.62),
		0.06,
		0.78,
		Vector3(0.24, 0.24, 0.24)
	)
	var mat_naval: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/container_side",
		"container_side",
		Color(0.24, 0.52, 0.74),
		0.45,
		0.55,
		Vector3(0.35, 0.35, 0.35)
	)
	var mat_trim := StandardMaterial3D.new()
	mat_trim.albedo_color = Color(0.14, 0.19, 0.25)
	mat_trim.metallic = 0.76
	mat_trim.roughness = 0.36

	var mat_cyan_guide := StandardMaterial3D.new()
	mat_cyan_guide.albedo_color = Color(0.20, 0.88, 1.0)
	mat_cyan_guide.emission_enabled = true
	mat_cyan_guide.emission = Color(0.18, 0.84, 1.0)
	mat_cyan_guide.emission_energy_multiplier = 1.65

	# 1. Margens externas em 4 lajes formando a bacia aberta do lago (-16.5 .. +16.5)
	var outer_half: float = 54.0
	var strip_d: float = outer_half - LAKE_HALF # 37.5m
	var mid_outer: float = LAKE_HALF + strip_d * 0.5 # 35.25m
	_create_ground_slab(map, "MarginNorth", Vector3(0.0, -0.5, -mid_outer), Vector3(outer_half * 2.0, 1.0, strip_d), mat_deck)
	_create_ground_slab(map, "MarginSouth", Vector3(0.0, -0.5, mid_outer), Vector3(outer_half * 2.0, 1.0, strip_d), mat_deck)
	_create_ground_slab(map, "MarginWest", Vector3(-mid_outer, -0.5, 0.0), Vector3(strip_d, 1.0, LAKE_HALF * 2.0), mat_deck)
	_create_ground_slab(map, "MarginEast", Vector3(mid_outer, -0.5, 0.0), Vector3(strip_d, 1.0, LAKE_HALF * 2.0), mat_deck)

	# 2. Leito sólido do lago profundo (y = -2.25 m) + paredes de contenção da bacia
	_create_ground_slab(map, "LakeBedFloor", Vector3(0.0, LAKE_BOTTOM_Y - 0.5, 0.0), Vector3(LAKE_HALF * 2.0 + 3.0, 1.0, LAKE_HALF * 2.0 + 3.0), mat_lakebed)

	var basin_h: float = absf(LAKE_BOTTOM_Y) - 0.02
	var basin_cy: float = LAKE_BOTTOM_Y + basin_h * 0.5
	# Paredes da bacia deixando vãos centrais de 5.4 m nos 4 pontos cardinais para as rampas das margens
	var seg_len: float = LAKE_HALF - 2.7
	var seg_off: float = 2.7 + seg_len * 0.5
	for sgn: float in [-1.0, 1.0]:
		_create_static_block(map, "BasinWallN_%d" % int(sgn), Vector3(sgn * seg_off, basin_cy, -LAKE_HALF - 0.35), Vector3(seg_len, basin_h, 0.7), mat_concrete, false)
		_create_static_block(map, "BasinWallS_%d" % int(sgn), Vector3(sgn * seg_off, basin_cy, LAKE_HALF + 0.35), Vector3(seg_len, basin_h, 0.7), mat_concrete, false)
		_create_static_block(map, "BasinWallW_%d" % int(sgn), Vector3(-LAKE_HALF - 0.35, basin_cy, sgn * seg_off), Vector3(0.7, basin_h, seg_len), mat_concrete, false)
		_create_static_block(map, "BasinWallE_%d" % int(sgn), Vector3(LAKE_HALF + 0.35, basin_cy, sgn * seg_off), Vector3(0.7, basin_h, seg_len), mat_concrete, false)
		if not is_headless:
			# Meio-fio tático chanfrado na borda da doca sem Z-fighting com o piso da margem
			_add_visual_box(map, Vector3(sgn * seg_off, 0.06, -LAKE_HALF - 0.22), Vector3(seg_len, 0.12, 0.44), mat_concrete)
			_add_visual_box(map, Vector3(sgn * seg_off, 0.06, LAKE_HALF + 0.22), Vector3(seg_len, 0.12, 0.44), mat_concrete)
			_add_visual_box(map, Vector3(-LAKE_HALF - 0.22, 0.06, sgn * seg_off), Vector3(0.44, 0.12, seg_len), mat_concrete)
			_add_visual_box(map, Vector3(LAKE_HALF + 0.22, 0.06, sgn * seg_off), Vector3(0.44, 0.12, seg_len), mat_concrete)

	# 3. Ilha Central Elevada do CORE (y = +0.25 m, base maciça ancorada no fundo do lago)
	var island_total_h: float = ISLAND_TOP_Y - LAKE_BOTTOM_Y # 2.50 m
	_create_ground_slab(
		map,
		"CoreIslandBase",
		Vector3(0.0, LAKE_BOTTOM_Y + island_total_h * 0.5, 0.0),
		Vector3(ISLAND_HALF * 2.0, island_total_h, ISLAND_HALF * 2.0),
		mat_concrete
	)
	if not is_headless:
		# Deck metálico PBR + moldura luminosa no topo da ilha do CORE
		var top_cap := MeshInstance3D.new()
		top_cap.name = "CoreIslandDeck"
		var cap_box := BoxMesh.new()
		cap_box.size = Vector3(ISLAND_HALF * 2.0 - 0.3, 0.08, ISLAND_HALF * 2.0 - 0.3)
		top_cap.mesh = cap_box
		top_cap.material_override = mat_island_steel
		top_cap.position = Vector3(0.0, ISLAND_TOP_Y + 0.01, 0.0)
		map.geometry_root.add_child(top_cap)

		for side_x: float in [-ISLAND_HALF + 0.12, ISLAND_HALF - 0.12]:
			_add_visual_box(map, Vector3(side_x, ISLAND_TOP_Y + 0.05, 0.0), Vector3(0.16, 0.07, ISLAND_HALF * 2.0 - 0.1), mat_cyan_guide)
		for side_z: float in [-ISLAND_HALF + 0.12, ISLAND_HALF - 0.12]:
			_add_visual_box(map, Vector3(0.0, ISLAND_TOP_Y + 0.05, side_z), Vector3(ISLAND_HALF * 2.0 - 0.1, 0.07, 0.16), mat_cyan_guide)

	# 4. 8 Rampas Submersas Suaves (4 saindo da Ilha do CORE + 4 saindo das Margens Externas)
	_build_submerged_ramp(map, "IslandRampN", Vector3(0.0, ISLAND_TOP_Y, -ISLAND_HALF), Vector3(0.0, LAKE_BOTTOM_Y, -10.4), 4.6, mat_concrete, mat_cyan_guide, is_headless)
	_build_submerged_ramp(map, "IslandRampS", Vector3(0.0, ISLAND_TOP_Y, ISLAND_HALF), Vector3(0.0, LAKE_BOTTOM_Y, 10.4), 4.6, mat_concrete, mat_cyan_guide, is_headless)
	_build_submerged_ramp(map, "IslandRampW", Vector3(-ISLAND_HALF, ISLAND_TOP_Y, 0.0), Vector3(-10.4, LAKE_BOTTOM_Y, 0.0), 4.6, mat_concrete, mat_cyan_guide, is_headless)
	_build_submerged_ramp(map, "IslandRampE", Vector3(ISLAND_HALF, ISLAND_TOP_Y, 0.0), Vector3(10.4, LAKE_BOTTOM_Y, 0.0), 4.6, mat_concrete, mat_cyan_guide, is_headless)

	_build_submerged_ramp(map, "ShoreRampN", Vector3(0.0, 0.0, -LAKE_HALF), Vector3(0.0, LAKE_BOTTOM_Y, -11.2), 5.4, mat_concrete, mat_cyan_guide, is_headless)
	_build_submerged_ramp(map, "ShoreRampS", Vector3(0.0, 0.0, LAKE_HALF), Vector3(0.0, LAKE_BOTTOM_Y, 11.2), 5.4, mat_concrete, mat_cyan_guide, is_headless)
	_build_submerged_ramp(map, "ShoreRampW", Vector3(-LAKE_HALF, 0.0, 0.0), Vector3(-11.2, LAKE_BOTTOM_Y, 0.0), 5.4, mat_concrete, mat_cyan_guide, is_headless)
	_build_submerged_ramp(map, "ShoreRampE", Vector3(LAKE_HALF, 0.0, 0.0), Vector3(11.2, LAKE_BOTTOM_Y, 0.0), 5.4, mat_concrete, mat_cyan_guide, is_headless)

	# 5. Volume Modular de Água Realista (`WaterVolume`) preenchendo o fosso de ~2.07 m
	var wv := WATER_VOLUME_SCENE.instantiate() as WaterVolume
	wv.name = "CentralMoatWater"
	var water_height: float = WATER_SURFACE_Y - LAKE_BOTTOM_Y # 2.07 m
	var water_cy: float = LAKE_BOTTOM_Y + water_height * 0.5
	wv.configure_volume(
		Vector3(0.0, water_cy, 0.0),
		Vector3(LAKE_HALF * 2.0 + 0.4, water_height, LAKE_HALF * 2.0 + 0.4),
		false
	)
	map.geometry_root.add_child(wv)

	# 6. Margens Elevadas Táticas (4 mirantes de cobertura ao redor do lago para fogo de apoio Co-op)
	var overlook_specs: Array[Dictionary] = [
		{"name": "OverlookNW", "pos": Vector3(-16.7, 1.35, -7.8), "size": Vector3(3.4, 0.35, 4.8), "ramp_from": Vector3(-18.5, 0.0, -11.2), "ramp_to": Vector3(-18.5, 1.35, -7.8)},
		{"name": "OverlookSE", "pos": Vector3(16.7, 1.35, 7.8), "size": Vector3(3.4, 0.35, 4.8), "ramp_from": Vector3(18.5, 0.0, 11.2), "ramp_to": Vector3(18.5, 1.35, 7.8)},
		{"name": "OverlookNE", "pos": Vector3(7.8, 1.35, -16.7), "size": Vector3(4.8, 0.35, 3.4), "ramp_from": Vector3(11.2, 0.0, -18.5), "ramp_to": Vector3(7.8, 1.35, -18.5)},
		{"name": "OverlookSW", "pos": Vector3(-7.8, 1.35, 16.7), "size": Vector3(4.8, 0.35, 3.4), "ramp_from": Vector3(-11.2, 0.0, 18.5), "ramp_to": Vector3(-7.8, 1.35, 18.5)},
	]
	for ov_idx: int in range(overlook_specs.size()):
		var ov: Dictionary = overlook_specs[ov_idx]
		var opos: Vector3 = ov["pos"] as Vector3
		var osz: Vector3 = ov["size"] as Vector3
		_create_ground_slab(map, str(ov["name"]) + "_Deck", opos - Vector3(0.0, osz.y * 0.5, 0.0), osz, mat_island_steel)
		_build_submerged_ramp(map, str(ov["name"]) + "_Ramp", ov["ramp_to"] as Vector3, ov["ramp_from"] as Vector3, 2.2, mat_concrete, mat_cyan_guide, is_headless)
		if not is_headless:
			# Pilares de apoio do mirante
			_add_visual_box(map, Vector3(opos.x, opos.y * 0.5, opos.z), Vector3(osz.x - 0.5, opos.y, osz.z - 0.5), mat_concrete)
		# Barreira de concreto fotogramétrica com colisão física real voltada para o lago (T75)
		var toward_lake := Vector3(-opos.x, 0.0, -opos.z).normalized()
		var b_pos := Vector3(opos.x + toward_lake.x * 1.15, opos.y, opos.z + toward_lake.z * 1.15)
		var byaw: float = atan2(toward_lake.x, toward_lake.z)
		map._create_static_prop_body(
			map.geometry_root,
			"OverlookBarrier_%d" % ov_idx,
			b_pos,
			Vector3(2.2, 0.92, 0.58),
			byaw,
			OutpostAlphaMap.LAYER_COVER,
			BARRIER_MODEL,
			Vector3(2.4, 0.95, 0.65),
			true,
			false
		)

	# 7. Muralhas perimetrais, 4 diques rasos externos (T29) e travessias ChannelBridgeNW/SE (T51)
	var wall_mat: ShaderMaterial = OutpostAlphaMap.HAZARD_MATERIAL
	map._create_wall_segment("WallNorth", Vector3(0.0, 1.6, -52.5), Vector3(106.0, 3.2, 1.5), wall_mat)
	map._create_wall_segment("WallSouth", Vector3(0.0, 1.6, 52.5), Vector3(106.0, 3.2, 1.5), wall_mat)
	map._create_wall_segment("WallWest", Vector3(-52.5, 1.6, 0.0), Vector3(1.5, 3.2, 106.0), wall_mat)
	map._create_wall_segment("WallEast", Vector3(52.5, 1.6, 0.0), Vector3(1.5, 3.2, 106.0), wall_mat)

	for wp: Vector3 in [
		Vector3(-20.0, 0.0, -20.0),
		Vector3(20.0, 0.0, -20.0),
		Vector3(-20.0, 0.0, 20.0),
		Vector3(20.0, 0.0, 20.0),
	]:
		map._spawn_hazard_zone(HazardZone.HazardType.SHALLOW_WATER, wp, Vector2(10.0, 10.0))

	# Rochas costeiras fotogramétricas realistas nas margens e semi-submersas nos cantos do lago (espuma natural!)
	for rc: Dictionary in [
		{"name": "CoastRockNW", "pos": Vector3(-34.0, 1.6, -28.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "CoastRockNE", "pos": Vector3(34.0, 1.6, -28.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "CoastRockSW", "pos": Vector3(-34.0, 1.6, 28.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "CoastRockSE", "pos": Vector3(34.0, 1.6, 28.0), "size": Vector3(8.0, 3.2, 6.0)},
		{"name": "PierBlockN_W", "pos": Vector3(-16.0, 1.5, -36.0), "size": Vector3(6.0, 3.0, 6.0)},
		{"name": "PierBlockN_E", "pos": Vector3(16.0, 1.5, -36.0), "size": Vector3(6.0, 3.0, 6.0)},
		{"name": "PierBlockS_W", "pos": Vector3(-16.0, 1.5, 36.0), "size": Vector3(6.0, 3.0, 6.0)},
		{"name": "PierBlockS_E", "pos": Vector3(16.0, 1.5, 36.0), "size": Vector3(6.0, 3.0, 6.0)},
	]:
		map._create_rock_formation(rc["name"], rc["pos"], rc["size"], mat_rock, mat_rock, COAST_ROCK_MODEL)

	# Afloramentos rochosos fotogramétricos emergindo dos 4 cantos do lago (sem bloquear rampas/rotas!)
	if not is_headless:
		for corner_rock: Dictionary in [
			{"pos": Vector3(-12.2, LAKE_BOTTOM_Y, -12.2), "sz": Vector3(4.2, 2.75, 4.0), "yaw": 0.4, "mdl": COAST_ROCK_MODEL},
			{"pos": Vector3(12.2, LAKE_BOTTOM_Y, -12.2), "sz": Vector3(4.0, 2.70, 3.8), "yaw": 1.8, "mdl": COAST_ROCK_MODEL},
			{"pos": Vector3(-12.2, LAKE_BOTTOM_Y, 12.2), "sz": Vector3(4.2, 2.75, 4.0), "yaw": 2.6, "mdl": COAST_ROCK_MODEL},
			{"pos": Vector3(12.2, LAKE_BOTTOM_Y, 12.2), "sz": Vector3(4.0, 2.80, 3.9), "yaw": 0.9, "mdl": COAST_ROCK_MODEL},
			{"pos": Vector3(-9.0, LAKE_BOTTOM_Y, -9.2), "sz": Vector3(2.4, 1.35, 2.2), "yaw": 1.2, "mdl": BOULDER_MODEL},
			{"pos": Vector3(9.2, LAKE_BOTTOM_Y, 9.0), "sz": Vector3(2.5, 1.40, 2.2), "yaw": 2.4, "mdl": BOULDER_MODEL},
			{"pos": Vector3(-9.2, LAKE_BOTTOM_Y, 9.2), "sz": Vector3(2.3, 1.35, 2.3), "yaw": 0.5, "mdl": BOULDER_MODEL},
			{"pos": Vector3(9.0, LAKE_BOTTOM_Y, -9.2), "sz": Vector3(2.4, 1.45, 2.1), "yaw": 3.0, "mdl": BOULDER_MODEL},
		]:
			var holder := Node3D.new()
			holder.position = corner_rock["pos"] as Vector3
			map.geometry_root.add_child(holder)
			AssetSwapHelper.attach_fitted_model(holder, str(corner_rock["mdl"]), corner_rock["sz"] as Vector3, true, float(corner_rock["yaw"]), 0.0, false)

		# Tubulações industriais submersas / costeiras para riqueza ambiental realista
		for pipe_p: Dictionary in [
			{"pos": Vector3(-16.2, -0.55, -7.8), "sz": Vector3(1.8, 1.2, 5.2), "yaw": 0.0},
			{"pos": Vector3(16.2, -0.55, 7.8), "sz": Vector3(1.8, 1.2, 5.2), "yaw": PI},
		]:
			var ph := Node3D.new()
			ph.position = pipe_p["pos"] as Vector3
			map.geometry_root.add_child(ph)
			AssetSwapHelper.attach_fitted_model(ph, PIPES_MODEL, pipe_p["sz"] as Vector3, true, float(pipe_p["yaw"]), 0.0, false)

	# Contêineres navais PBR e barreiras de margem
	for nc: Dictionary in [
		{"name": "CargoNavalW", "pos": Vector3(-34.0, 1.3, -11.0), "size": Vector3(5.4, 2.6, 2.6)},
		{"name": "CargoNavalE", "pos": Vector3(34.0, 1.3, 11.0), "size": Vector3(5.4, 2.6, 2.6)},
		{"name": "FuelRigNW", "pos": Vector3(-37.0, 1.0, -34.0), "size": Vector3(3.6, 2.0, 2.4)},
		{"name": "FuelRigSE", "pos": Vector3(37.0, 1.0, 34.0), "size": Vector3(3.6, 2.0, 2.4)},
	]:
		map._create_industrial_container(nc["name"], nc["pos"], nc["size"], mat_naval, mat_trim)

	_spawn_coastal_pads_and_beacons(map, Color(0.20, 0.92, 1.0))
	map._create_coastal_crossings(mat_cyan_guide)
	_spawn_coastal_dropships_and_lights(map, is_headless)

	# Horizonte oceânico 360° construído apenas FORA da arena (±53.8 m), sem nunca cruzar o lago central
	var ocean_mat := ShaderMaterial.new()
	ocean_mat.shader = REALISTIC_WATER_SHADER
	ocean_mat.set_shader_parameter("wave_amp", 0.08)
	ocean_mat.set_shader_parameter("beers_law", 0.85)
	_build_outer_ocean_horizon(map, ocean_mat, is_headless)


static func _spawn_coastal_pads_and_beacons(map: OutpostAlphaMap, led_color: Color) -> void:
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
	var pad_mat_hazard: ShaderMaterial = OutpostAlphaMap.HAZARD_MATERIAL
	for i: int in range(map.turret_pad_positions.size()):
		map._create_turret_pad(i + 1, map.turret_pad_positions[i], pad_mat_outer, pad_mat_hazard, pad_mat_led)

	# Balizas perimetrais nas 4 bordas secas da margem externa (fora dos diques ±20m e nunca dentro do lago)
	for corner: Vector3 in [
		Vector3(-14.2, 0.0, -15.5),
		Vector3(14.2, 0.0, -15.5),
		Vector3(-14.2, 0.0, 15.5),
		Vector3(14.2, 0.0, 15.5),
	]:
		map._create_perimeter_beacon(corner)

	var spawn_ring_mat := StandardMaterial3D.new()
	spawn_ring_mat.albedo_color = Color(0.95, 0.18, 0.16, 1.0)
	spawn_ring_mat.emission_enabled = true
	spawn_ring_mat.emission = Color(0.9, 0.15, 0.12, 1.0)
	spawn_ring_mat.emission_energy_multiplier = 1.8
	for sp: Vector3 in map.enemy_spawn_points:
		map._create_spawn_beacon(sp, spawn_ring_mat)


static func _spawn_coastal_dropships_and_lights(map: OutpostAlphaMap, is_headless: bool) -> void:
	# Naves cargueiras nos setores externos da estação
	var ship_positions: Array[Dictionary] = [
		{"pos": Vector3(-41.0, 0.0, -40.0), "yaw": 0.65},
		{"pos": Vector3(41.0, 0.0, 40.0), "yaw": -2.45},
	]
	for idx: int in range(ship_positions.size()):
		var sp: Dictionary = ship_positions[idx]
		map._create_static_prop_body(
			map.geometry_root,
			"DropshipProp_%d" % idx,
			sp["pos"] as Vector3,
			Vector3(7.4, 2.7, 7.4),
			float(sp["yaw"]),
			OutpostAlphaMap.LAYER_WORLD_STATIC,
			"res://assets/models/environment/dropship_challenger.glb",
			Vector3(8.2, 2.8, 8.2),
			true,
			true
		)
	# Torres de refletores nas margens secas iluminando o lago (StaticBody3D em servidor e cliente; zero OmniLight3D)
	for fi: int in range(4):
		var sx: float = -13.2 if (fi % 2 == 0) else 13.2
		var sz: float = -16.4 if (fi < 2) else 16.4
		var pos := Vector3(sx, 0.0, sz)
		var yaw: float = atan2(-pos.x, -pos.z)
		map._create_static_prop_body(
			map.geometry_root,
			"FloodLightTower_%d" % fi,
			pos,
			Vector3(1.1, 3.6, 1.1),
			yaw,
			OutpostAlphaMap.LAYER_COVER,
			"res://assets/models/environment/industrial_floodlight.glb",
			Vector3(1.4, 4.8, 1.4),
			true,
			true
		)
	# Caixas táticas fotogramétricas nas margens externas (colisão real + T75 >= 10 props)
	for ci: int in range(2):
		var cpos: Vector3 = Vector3(-26.0, 0.0, -29.0) if ci == 0 else Vector3(26.0, 0.0, 29.0)
		map._create_static_prop_body(
			map.geometry_root,
			"CoastalCrate_%d" % ci,
			cpos,
			Vector3(1.4, 1.25, 1.4),
			0.35 if ci == 0 else -0.45,
			OutpostAlphaMap.LAYER_COVER,
			OutpostAlphaMap.CARGO_CRATE_MODEL,
			Vector3(1.5, 1.35, 1.5),
			true,
			true
		)
	# Pontos táticos de barris explosivos e pouso de Drop Pods nas margens secas (T76/T77)
	map._populate_explosive_barrel_points(false)
	map._populate_drop_pod_points(false)


static func _build_outer_ocean_horizon(map: OutpostAlphaMap, ocean_mat: Material, is_headless: bool) -> void:
	if is_headless:
		return
	var outer := Node3D.new()
	outer.name = "OuterLandscapeVisual"
	map.geometry_root.add_child(outer)

	# 4 faixas oceânicas ao redor da estação (±53.8 m até ±270 m) — centro 100% livre para o lago profundo
	var inner_e: float = 53.8
	var outer_e: float = 270.0
	var band: float = outer_e - inner_e
	var mid_o: float = inner_e + band * 0.5
	var strips: Array[Dictionary] = [
		{"pos": Vector3(0.0, -0.35, -mid_o), "sz": Vector2(outer_e * 2.0, band)},
		{"pos": Vector3(0.0, -0.35, mid_o), "sz": Vector2(outer_e * 2.0, band)},
		{"pos": Vector3(-mid_o, -0.35, 0.0), "sz": Vector2(band, inner_e * 2.0)},
		{"pos": Vector3(mid_o, -0.35, 0.0), "sz": Vector2(band, inner_e * 2.0)},
	]
	for st: Dictionary in strips:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = st["sz"] as Vector2
		pm.subdivide_width = 16
		pm.subdivide_depth = 16
		mi.mesh = pm
		mi.position = st["pos"] as Vector3
		mi.material_override = ocean_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		outer.add_child(mi)

	var rng := RandomNumberGenerator.new()
	rng.seed = 3104
	for i: int in range(28):
		var ang: float = (TAU * float(i) / 28.0) + rng.randf_range(-0.14, 0.14)
		var dist: float = rng.randf_range(66.0, 118.0)
		var sc: float = rng.randf_range(14.0, 22.0)
		var holder := Node3D.new()
		holder.position = Vector3(cos(ang) * dist, -0.25, sin(ang) * dist)
		outer.add_child(holder)
		AssetSwapHelper.attach_fitted_model(holder, ROCK09_MODEL, Vector3(sc, sc * 0.72, sc), true, rng.randf_range(0.0, TAU), 0.0, false)


static func _create_ground_slab(map: OutpostAlphaMap, node_name: String, pos: Vector3, sz: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = 1 << (OutpostAlphaMap.LAYER_WORLD_STATIC - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")
	body.position = pos

	var shape := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	shape.shape = bx
	body.add_child(shape)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		body.add_child(mi)

	map.geometry_root.add_child(body)
	return body


static func _create_static_block(map: OutpostAlphaMap, node_name: String, pos: Vector3, sz: Vector3, mat: Material, register_rect: bool = true) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = OutpostAlphaMap.LAYER_WORLD_STATIC | OutpostAlphaMap.LAYER_COVER
	body.collision_mask = 0
	body.position = pos

	var shape := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	shape.shape = bx
	body.add_child(shape)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = sz
		mi.mesh = bm
		mi.material_override = mat
		body.add_child(mi)

	map.geometry_root.add_child(body)
	if register_rect:
		map.static_obstacle_rects.append(Rect2(pos.x - sz.x * 0.5, pos.z - sz.z * 0.5, sz.x, sz.z))
	return body


static func _build_submerged_ramp(
	map: OutpostAlphaMap,
	node_name: String,
	top_edge: Vector3,
	bottom_edge: Vector3,
	width: float,
	mat: Material,
	guide_mat: Material,
	is_headless: bool
) -> void:
	var diff: Vector3 = bottom_edge - top_edge
	var horiz := Vector2(diff.x, diff.z)
	var run_len: float = maxf(0.5, horiz.length())
	var rise: float = top_edge.y - bottom_edge.y
	var slope_len: float = sqrt(run_len * run_len + rise * rise)
	var pitch: float = atan2(rise, run_len)
	var yaw: float = atan2(diff.x, diff.z)

	var thickness: float = 0.42
	var mid: Vector3 = (top_edge + bottom_edge) * 0.5
	var normal_up := Vector3(0.0, cos(pitch), 0.0)
	var body := StaticBody3D.new()
	body.name = node_name
	body.collision_layer = OutpostAlphaMap.LAYER_WORLD_STATIC
	body.collision_mask = 0
	body.position = mid - normal_up * (thickness * 0.5)
	body.rotation = Vector3(pitch, yaw, 0.0)

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, thickness, slope_len + 0.35)
	cs.shape = bs
	body.add_child(cs)

	if not is_headless:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = bs.size
		mi.mesh = bm
		mi.material_override = mat
		body.add_child(mi)

		# Faixas guias laterais ciano para localizar rapidamente as rampas de saída da água
		for sx: float in [-width * 0.46, width * 0.46]:
			var gm := MeshInstance3D.new()
			var gb := BoxMesh.new()
			gb.size = Vector3(0.14, 0.08, slope_len)
			gm.mesh = gb
			gm.material_override = guide_mat
			gm.position = Vector3(sx, thickness * 0.5 + 0.03, 0.0)
			body.add_child(gm)

	map.geometry_root.add_child(body)


static func _add_visual_box(map: OutpostAlphaMap, pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	map.geometry_root.add_child(mi)
