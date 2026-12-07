class_name FrontierValleyBuilder
extends RefCounted
## SP14.1 — Setor Fronteira (Vale Industrial Aberto):
## Mapa aberto orgânico e assimétrico (sem formato de caixa quadrada), cercado por encostas
## rochosas naturais Poly Haven, 3 mirantes elevados assimétricos com rampas físicas para Sniper,
## estradas industriais convergentes ao CORE, pontos de Drop Pod e barris explosivos.
## Estritamente ZERO OmniLight3D.

const ROCK_MODELS: Array[String] = [
	"res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf",
	"res://assets/models/nature/namaqualand_boulder_04/namaqualand_boulder_04_1k.gltf",
	"res://assets/models/nature/rock_07/rock_07_1k.gltf",
	"res://assets/models/nature/rock_09/rock_09_1k.gltf",
	"res://assets/models/environment/boulder_01/boulder_01_1k.gltf",
	"res://assets/models/nature/namaqualand_boulder_02/namaqualand_boulder_02_1k.gltf",
]
const MOSS_ROCK_MODEL: String = "res://assets/models/nature/rock_moss_set_01/rock_moss_set_01_1k.gltf"
const SHRUB_MODELS: Array[String] = [
	"res://assets/models/nature/shrub_01/shrub_01_1k.gltf",
	"res://assets/models/nature/shrub_02/shrub_02_1k.gltf",
	"res://assets/models/nature/fern_02/fern_02_1k.gltf",
]
const PINE_MODEL: String = "res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf"
const TRUNK_MODEL: String = "res://assets/models/nature/dead_tree_trunk/dead_tree_trunk_1k.gltf"
const BARRIER_MODEL: String = "res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
const PIPES_MODEL: String = "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"
const GENERATOR_MODEL: String = "res://assets/models/environment/portable_generator/portable_generator_1k.gltf"
const UTILITY_MODEL: String = "res://assets/models/environment/utility_box_02/utility_box_02_1k.gltf"
const CRATE_MODEL: String = "res://assets/models/environment/wooden_crate_01/wooden_crate_01_1k.gltf"
const DROPSHIP_MODEL: String = "res://assets/models/environment/dropship_challenger.glb"
const FLOOD_LIGHT_MODEL: String = "res://assets/models/environment/flood_lights/flood_lights_1k.gltf"


static func build(map: OutpostAlphaMap) -> void:
	map.static_obstacle_rects.clear()
	map.elevated_decks.clear()
	map.skybridges.clear()
	map.interior_roof_root = null
	map.map_half_extent = 62.0
	map.is_enclosed_map = false
	map.player_speed_multiplier = 1.0
	map.player_dash_cd_multiplier = 1.0
	map.enemy_speed_multiplier = 1.0
	map.core_spawn_position = Vector3.ZERO

	# 4 acessos orgânicos assimétricos vindos das gargantas do vale
	map.enemy_spawn_points = [
		Vector3(-12.0, 0.0, -50.0), # Garganta Norte-Oeste
		Vector3(24.0, 0.0, -46.0),  # Passo Nordeste
		Vector3(-48.0, 0.0, 14.0),  # Estrada Oeste
		Vector3(38.0, 0.0, 42.0),   # Desfiladeiro Sudeste
	]
	map.player_spawn_points = [
		Vector3(-5.0, 0.0, -5.0),
		Vector3(5.0, 0.0, -5.0),
		Vector3(-5.0, 0.0, 5.0),
		Vector3(5.0, 0.0, 5.0),
	]
	# 12 bases táticas: 7 no vale + 5 nos 3 mirantes elevados assimétricos
	map.turret_pad_positions = [
		Vector3(-6.0, 0.0, -14.0),
		Vector3(7.0, 0.0, -13.0),
		Vector3(-14.0, 0.0, 5.0),
		Vector3(14.0, 0.0, 8.0),
		Vector3(-4.0, 0.0, 15.0),
		Vector3(26.0, 0.0, -24.0),
		Vector3(-28.0, 0.0, 26.0),
		# Mirante Noroeste (Sniper Ridge, y = 2.6)
		Vector3(-24.0, 2.6, -24.0),
		Vector3(-18.0, 2.6, -24.0),
		# Plataforma Logística Leste (y = 2.4)
		Vector3(31.0, 2.4, -3.0),
		Vector3(31.0, 2.4, 5.0),
		# Terraço de Mineração Sudoeste (y = 2.2)
		Vector3(-14.0, 2.2, 31.0),
	]
	map.supply_drop_positions = [
		Vector3(-34.0, 0.0, -10.0),
		Vector3(14.0, 0.0, -34.0),
		Vector3(40.0, 0.0, -22.0),
		Vector3(-34.0, 0.0, 34.0),
		Vector3(18.0, 0.0, 32.0),
		Vector3(0.0, 0.0, -30.0),
	]
	map.drop_pod_landing_points = [
		Vector3(-32.0, 0.0, -34.0),
		Vector3(38.0, 0.0, -32.0),
		Vector3(-38.0, 0.0, 4.0),
		Vector3(44.0, 0.0, 16.0),
		Vector3(-22.0, 0.0, 44.0),
		Vector3(14.0, 0.0, 44.0),
	]
	map.explosive_barrel_spawn_points = [
		Vector3(-10.0, 0.0, -24.0),
		Vector3(-11.4, 0.0, -24.6),
		Vector3(18.0, 0.0, -28.0),
		Vector3(19.4, 0.0, -27.4),
		Vector3(-24.0, 0.0, 10.0),
		Vector3(-25.3, 0.0, 10.8),
		Vector3(21.0, 0.0, 19.0),
		Vector3(22.4, 0.0, 18.6),
		Vector3(-2.0, 0.0, 30.0),
		Vector3(36.0, 0.0, -14.0),
	]

	var rendered: bool = not DisplayServer.get_name().to_lower().contains("headless")

	# 1. Terreno amplo do Vale Industrial (shader PBR de terra/areia/asfalto sem grade quadrada)
	var terrain_mat := ShaderMaterial.new()
	terrain_mat.shader = OutpostAlphaMap.TERRAIN_SHADER
	terrain_mat.set_shader_parameter("sand_color", Color(0.56, 0.48, 0.39, 1.0))
	terrain_mat.set_shader_parameter("rock_color", Color(0.32, 0.28, 0.25, 1.0))
	terrain_mat.set_shader_parameter("road_color", Color(0.19, 0.20, 0.22, 1.0))
	terrain_mat.set_shader_parameter("grid_tint", Color(0.52, 0.50, 0.44, 1.0))
	terrain_mat.set_shader_parameter("arena_half_extent", map.map_half_extent)
	terrain_mat.set_shader_parameter("plaza_half_extent", 11.5)
	if rendered:
		terrain_mat.set_shader_parameter("sand_albedo_tex", load("res://assets/textures/pbr/aerial_sand/aerial_sand_diff_1k.jpg"))
		terrain_mat.set_shader_parameter("rock_albedo_tex", load("res://assets/textures/pbr/aerial_rocks_04/aerial_rocks_04_diff_1k.jpg"))
		terrain_mat.set_shader_parameter("road_albedo_tex", load("res://assets/textures/pbr/asphalt_track/asphalt_track_diff_1k.jpg"))
		terrain_mat.set_shader_parameter("plaza_albedo_tex", load("res://assets/textures/pbr/brushed_concrete_03/brushed_concrete_03_diff_1k.jpg"))
		terrain_mat.set_shader_parameter("plaza_normal_tex", load("res://assets/textures/pbr/brushed_concrete_03/brushed_concrete_03_nor_gl_1k.jpg"))
	map._create_ground_body(terrain_mat)

	# 2. Perímetro orgânico em encosta rochosa octogonal irregular (sai 100% da caixa quadrada!)
	_build_organic_valley_rim(map, rendered)

	# 3. Miolo do CORE integrado ao terreno (plataforma circular chanfrada + acessos de cascalho/concreto)
	if rendered:
		_build_valley_core_hub(map)

	# 4. Três mirantes elevados assimétricos com rampas físicas (Sniper Ridge NW, Plataforma Leste, Terraço SW)
	var concrete_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.30, 0.31, 0.33),
		0.18,
		0.76,
		Vector3(0.28, 0.28, 0.28)
	)
	var steel_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.20, 0.22, 0.26),
		0.76,
		0.38,
		Vector3(0.55, 0.55, 0.55)
	)
	# Mirante 1: Sniper Ridge Noroeste (y=2.6, rampa descendo ao Sul)
	_build_asymmetric_overlook(
		map, "SniperRidgeNW", Vector3(-21.0, 0.0, -24.0), Vector2(13.0, 9.0), 2.6,
		Vector3(0.0, 0.0, 1.0), 6.2, 4.4, concrete_mat, steel_mat, rendered
	)
	# Mirante 2: Plataforma Logística Leste (y=2.4, rampa descendo ao Oeste)
	_build_asymmetric_overlook(
		map, "LogisticsDeckEast", Vector3(31.0, 0.0, 1.0), Vector2(9.5, 15.0), 2.4,
		Vector3(-1.0, 0.0, 0.0), 5.8, 4.4, concrete_mat, steel_mat, rendered
	)
	# Mirante 3: Terraço de Mineração Sudoeste (y=2.2, rampa descendo ao Norte)
	_build_asymmetric_overlook(
		map, "MiningTerraceSW", Vector3(-14.0, 0.0, 31.0), Vector2(11.0, 8.5), 2.2,
		Vector3(0.0, 0.0, -1.0), 5.4, 4.2, concrete_mat, steel_mat, rendered
	)

	# 5. Coberturas orgânicas (afloramentos de rocha, barricadas de concreto PBR e módulos industriais físicos)
	_build_valley_tactical_cover(map, rendered)

	# 6. 12 Bases de torreta + 4 Portais de túnel PBR nos acessos do vale
	map._spawn_common_pads_and_beacons(Color(0.95, 0.62, 0.16))
	var spawn_ring_mat := StandardMaterial3D.new()
	spawn_ring_mat.albedo_color = Color(0.96, 0.32, 0.16)
	spawn_ring_mat.emission_enabled = true
	spawn_ring_mat.emission = Color(0.96, 0.28, 0.12)
	spawn_ring_mat.emission_energy_multiplier = 2.0
	for sp: Vector3 in map.enemy_spawn_points:
		map._create_spawn_beacon(sp, spawn_ring_mat)

	# 7. Vegetação natural árida/serrana, naves, refletores com física e horizontes rochosos distantes
	_build_valley_landmarks_and_foliage(map, rendered)


static func _build_organic_valley_rim(map: OutpostAlphaMap, rendered: bool) -> void:
	var rim_root := Node3D.new()
	rim_root.name = "OrganicValleyRim"
	map.geometry_root.add_child(rim_root)

	# 12 segmentos irregulares formando uma bacia oval-orgânica (raio ~55..60m) em vez de quadrado
	var seg_count: int = 12
	var rim_radii: Array[float] = [56.0, 58.0, 54.0, 59.0, 56.0, 55.0, 58.0, 55.0, 57.0, 54.0, 59.0, 56.0]
	for i: int in range(seg_count):
		var a0: float = TAU * float(i) / float(seg_count)
		var a1: float = TAU * float(i + 1) / float(seg_count)
		var p0 := Vector3(cos(a0) * rim_radii[i], 0.0, sin(a0) * rim_radii[i])
		var p1 := Vector3(cos(a1) * rim_radii[(i + 1) % seg_count], 0.0, sin(a1) * rim_radii[(i + 1) % seg_count])
		var mid: Vector3 = (p0 + p1) * 0.5
		var span_vec: Vector3 = p1 - p0
		var seg_len: float = span_vec.length() + 4.5
		var seg_yaw: float = atan2(-span_vec.z, span_vec.x)

		# Colisor invisível ajustado à encosta rochosa para impedir saída do vale
		var body := StaticBody3D.new()
		body.name = "ValleyRimCollider_%d" % i
		body.position = Vector3(mid.x, 3.2, mid.z)
		body.rotation.y = seg_yaw
		body.collision_layer = 1 << (OutpostAlphaMap.LAYER_WORLD_STATIC - 1)
		body.collision_mask = 0
		body.add_to_group(&"navigation_source")
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(seg_len, 6.4, 4.2)
		col.shape = box
		body.add_child(col)
		rim_root.add_child(body)

		if rendered:
			# 3 grandes afloramentos rochosos Poly Haven por segmento formando penhasco natural contínuo
			for sub: int in range(3):
				var f: float = (float(sub) + 0.5) / 3.0
				var r_pos: Vector3 = p0.lerp(p1, f) + mid.normalized() * (1.8 if sub == 1 else 0.9)
				var rock_h := Node3D.new()
				rock_h.position = Vector3(r_pos.x, -0.4, r_pos.z)
				rim_root.add_child(rock_h)
				var model_path: String = ROCK_MODELS[(i * 3 + sub) % ROCK_MODELS.size()]
				var w_s: float = 12.5 + float((i + sub) % 3) * 2.4
				var h_s: float = 8.2 + float((i * 2 + sub) % 4) * 2.1
				var rm: Node3D = AssetSwapHelper.attach_fitted_model(
					rock_h, model_path, Vector3(w_s, h_s, 11.0), false, a0 + float(sub) * 1.1, 0.0
				)
				if rm != null:
					AssetSwapHelper.apply_rim_or_tint_to_meshes(rm, Color(0.76, 0.62, 0.52), 0.0)

	# Anel externo de montanhas e platôs ao longe (horizonte aberto cinematográfico em FPS)
	if rendered:
		var horizon := Node3D.new()
		horizon.name = "ValleyDistantHorizon"
		map.geometry_root.add_child(horizon)
		for k: int in range(18):
			var ang: float = TAU * float(k) / 18.0 + 0.14
			var dist: float = 96.0 + float(k % 3) * 26.0
			var h_node := Node3D.new()
			h_node.position = Vector3(cos(ang) * dist, -2.5, sin(ang) * dist)
			horizon.add_child(h_node)
			var m_path: String = ROCK_MODELS[k % ROCK_MODELS.size()]
			var h_scale: float = 24.0 + float(k % 4) * 9.5
			var w_scale: float = 34.0 + float(k % 3) * 12.0
			var mt: Node3D = AssetSwapHelper.attach_fitted_model(
				h_node, m_path, Vector3(w_scale, h_scale, w_scale * 0.85), false, ang * 1.7, 0.0
			)
			if mt != null:
				AssetSwapHelper.apply_rim_or_tint_to_meshes(mt, Color(0.64, 0.54, 0.48), 0.0)


static func _build_valley_core_hub(map: OutpostAlphaMap) -> void:
	var hub := Node3D.new()
	hub.name = "FrontierCoreHub"
	map.geometry_root.add_child(hub)

	var concrete_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.28, 0.29, 0.31),
		0.15,
		0.78,
		Vector3(0.35, 0.35, 0.35)
	)
	var steel_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.18, 0.20, 0.24),
		0.80,
		0.36,
		Vector3(0.7, 0.7, 0.7)
	)

	# Laje octogonal rasa integrada ao solo do vale ao redor do CORE (sem degrau alto)
	var pad := MeshInstance3D.new()
	var pad_m := CylinderMesh.new()
	pad_m.top_radius = 10.6
	pad_m.bottom_radius = 11.4
	pad_m.height = 0.08
	pad_m.radial_segments = 8
	pad.mesh = pad_m
	pad.position = Vector3(0.0, 0.04, 0.0)
	pad.rotation.y = PI * 0.125
	pad.material_override = concrete_mat
	hub.add_child(pad)

	var inner_ring := MeshInstance3D.new()
	var ir_m := CylinderMesh.new()
	ir_m.top_radius = 4.6
	ir_m.bottom_radius = 4.9
	ir_m.height = 0.10
	ir_m.radial_segments = 16
	inner_ring.mesh = ir_m
	inner_ring.position = Vector3(0.0, 0.05, 0.0)
	inner_ring.material_override = steel_mat
	hub.add_child(inner_ring)

	# 4 estradas de acesso industriais convergindo dos 4 pontos de entrada para o miolo
	for sp: Vector3 in map.enemy_spawn_points:
		var road_dir: Vector3 = Vector3(sp.x, 0.0, sp.z)
		var road_len: float = road_dir.length() - 10.0
		if road_len <= 4.0:
			continue
		var norm: Vector3 = road_dir.normalized()
		var road := MeshInstance3D.new()
		var r_m := BoxMesh.new()
		r_m.size = Vector3(5.4, 0.03, road_len)
		road.mesh = r_m
		road.position = norm * (10.0 + road_len * 0.5) + Vector3(0.0, 0.018, 0.0)
		road.rotation.y = atan2(norm.x, norm.z)
		road.material_override = steel_mat
		hub.add_child(road)


static func _build_asymmetric_overlook(
	map: OutpostAlphaMap,
	deck_name: String,
	center: Vector3,
	deck_size: Vector2,
	height: float,
	ramp_dir: Vector3,
	ramp_run: float,
	ramp_width: float,
	concrete_mat: Material,
	steel_mat: Material,
	rendered: bool
) -> void:
	var deck_root := Node3D.new()
	deck_root.name = deck_name
	map.geometry_root.add_child(deck_root)

	# Corpo principal do platô elevado (com colisão real para Jolt e NavMesh)
	var body := StaticBody3D.new()
	body.name = "%s_Body" % deck_name
	body.position = Vector3(center.x, height * 0.5, center.z)
	body.collision_layer = 1 << (OutpostAlphaMap.LAYER_WORLD_STATIC - 1)
	body.collision_mask = 0
	body.add_to_group(&"navigation_source")
	body.add_to_group(&"map_solid_prop")
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(deck_size.x, height, deck_size.y)
	col.shape = box
	body.add_child(col)

	var mesh_i := MeshInstance3D.new()
	mesh_i.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(deck_size.x, height, deck_size.y), 0.14)
	mesh_i.material_override = concrete_mat
	body.add_child(mesh_i)

	if rendered:
		var cap := MeshInstance3D.new()
		var cap_m := BoxMesh.new()
		cap_m.size = Vector3(deck_size.x + 0.16, 0.18, deck_size.y + 0.16)
		cap.mesh = cap_m
		cap.position = Vector3(0.0, height * 0.5 - 0.08, 0.0)
		cap.material_override = steel_mat
		body.add_child(cap)
	deck_root.add_child(body)

	# Rampa física navegável acoplada à face indicada por ramp_dir
	var dir_n: Vector3 = Vector3(ramp_dir.x, 0.0, ramp_dir.z).normalized()
	var half_along: float = (deck_size.y * 0.5) if absf(dir_n.z) > 0.5 else (deck_size.x * 0.5)
	var ramp_len: float = Vector2(ramp_run, height).length()
	var ramp_angle: float = atan2(height, ramp_run)
	var ramp_mid: Vector3 = center + dir_n * (half_along + ramp_run * 0.5) + Vector3(0.0, height * 0.5 - 0.15, 0.0)
	var ramp_yaw: float = atan2(dir_n.x, dir_n.z)

	var ramp_body := StaticBody3D.new()
	ramp_body.name = "%s_Ramp" % deck_name
	ramp_body.position = ramp_mid
	ramp_body.rotation.y = ramp_yaw
	ramp_body.rotation.x = ramp_angle
	ramp_body.collision_layer = 1 << (OutpostAlphaMap.LAYER_WORLD_STATIC - 1)
	ramp_body.collision_mask = 0
	ramp_body.add_to_group(&"navigation_source")
	var r_col := CollisionShape3D.new()
	var r_box := BoxShape3D.new()
	r_box.size = Vector3(ramp_width, 0.34, ramp_len + 0.45)
	r_col.shape = r_box
	ramp_body.add_child(r_col)
	var r_mi := MeshInstance3D.new()
	var r_m := BoxMesh.new()
	r_m.size = Vector3(ramp_width, 0.34, ramp_len + 0.45)
	r_mi.mesh = r_m
	r_mi.material_override = steel_mat
	ramp_body.add_child(r_mi)
	deck_root.add_child(ramp_body)

	# Registra metadados do deck elevado (sem bloquear pads elevados no AStarGrid2D)
	map.elevated_decks.append({
		"name": deck_name,
		"center": center,
		"size": deck_size,
		"height": height,
	})

	# Rochas naturais abraçando as laterais do mirante + mureta tática no topo para Sniper
	if rendered:
		var side_v := Vector3(-dir_n.z, 0.0, dir_n.x)
		for s: float in [-1.0, 1.0]:
			var r_h := Node3D.new()
			r_h.position = center - dir_n * (half_along + 0.4) + side_v * (s * 4.2)
			deck_root.add_child(r_h)
			AssetSwapHelper.attach_fitted_model(r_h, MOSS_ROCK_MODEL, Vector3(4.2, height + 0.7, 3.8), false, s * 1.1, 0.0)
		# Cobertura de concreto PBR na borda oposta à rampa (altura ideal para agachar/mirar em FPS)
		var cover_pos: Vector3 = center - dir_n * (half_along - 0.85) + Vector3(0.0, height, 0.0)
		map._create_static_prop_body(
			deck_root,
			"%s_SniperBarrier" % deck_name,
			cover_pos,
			Vector3(3.6, 1.15, 0.85),
			ramp_yaw,
			OutpostAlphaMap.LAYER_COVER,
			BARRIER_MODEL,
			Vector3(3.8, 1.25, 0.95),
			false,
			false
		)


static func _build_valley_tactical_cover(map: OutpostAlphaMap, rendered: bool) -> void:
	var cover_root := Node3D.new()
	cover_root.name = "ValleyTacticalCover"
	map.geometry_root.add_child(cover_root)

	# Barricadas de concreto PBR reais em posições assimétricas com altura útil em FPS
	var barriers: Array[Dictionary] = [
		{"name": "ValleyBarrier_N1", "pos": Vector3(-5.0, 0.0, -24.0), "yaw": 0.18},
		{"name": "ValleyBarrier_NE1", "pos": Vector3(16.0, 0.0, -18.0), "yaw": -0.45},
		{"name": "ValleyBarrier_W1", "pos": Vector3(-24.0, 0.0, -4.0), "yaw": 1.38},
		{"name": "ValleyBarrier_SW1", "pos": Vector3(-20.0, 0.0, 16.0), "yaw": 0.62},
		{"name": "ValleyBarrier_S1", "pos": Vector3(6.0, 0.0, 22.0), "yaw": -0.22},
		{"name": "ValleyBarrier_SE1", "pos": Vector3(24.0, 0.0, 24.0), "yaw": 0.72},
		{"name": "ValleyBarrier_OuterN", "pos": Vector3(6.0, 0.0, -37.0), "yaw": -0.15},
		{"name": "ValleyBarrier_OuterW", "pos": Vector3(-36.0, 0.0, 18.0), "yaw": 1.15},
	]
	for b: Dictionary in barriers:
		map._create_static_prop_body(
			cover_root,
			b["name"],
			b["pos"],
			Vector3(3.8, 1.35, 0.95),
			float(b["yaw"]),
			OutpostAlphaMap.LAYER_COVER,
			BARRIER_MODEL,
			Vector3(4.0, 1.45, 1.05),
			false,
			true
		)

	# Afloramentos rochosos no interior do vale quebrando linhas de visão longas
	var boulders: Array[Dictionary] = [
		{"name": "ValleyRock_NW", "pos": Vector3(-36.0, 0.0, -22.0), "size": Vector3(5.6, 3.2, 4.8), "yaw": 0.4},
		{"name": "ValleyRock_NE", "pos": Vector3(36.0, 0.0, -20.0), "size": Vector3(5.2, 3.0, 5.4), "yaw": 1.1},
		{"name": "ValleyRock_SW", "pos": Vector3(-34.0, 0.0, 24.0), "size": Vector3(5.4, 2.9, 4.4), "yaw": 2.1},
		{"name": "ValleyRock_SE", "pos": Vector3(14.0, 0.0, 36.0), "size": Vector3(5.8, 3.1, 4.6), "yaw": -0.6},
		{"name": "ValleyRock_MidN", "pos": Vector3(4.0, 0.0, -29.0), "size": Vector3(4.4, 2.5, 3.8), "yaw": 0.8},
	]
	for idx: int in range(boulders.size()):
		var r: Dictionary = boulders[idx]
		map._create_static_prop_body(
			cover_root,
			r["name"],
			r["pos"],
			r["size"],
			float(r["yaw"]),
			OutpostAlphaMap.LAYER_COVER,
			ROCK_MODELS[idx % ROCK_MODELS.size()],
			r["size"] * 1.12,
			false,
			true
		)

	# Módulos industriais com colisão real (geradores, caixas de suprimento e dutos de campo)
	var industrial_props: Array[Dictionary] = [
		{"name": "ValleyPipe_N", "pos": Vector3(-2.0, 0.0, -40.0), "col": Vector3(5.8, 1.8, 1.4), "yaw": 0.12, "model": PIPES_MODEL},
		{"name": "ValleyGen_E", "pos": Vector3(22.0, 0.0, -10.0), "col": Vector3(2.8, 1.6, 1.9), "yaw": 0.8, "model": GENERATOR_MODEL},
		{"name": "ValleyUtility_W", "pos": Vector3(-18.0, 0.0, -11.0), "col": Vector3(2.2, 1.7, 1.8), "yaw": -0.4, "model": UTILITY_MODEL},
		{"name": "ValleyCrate_S", "pos": Vector3(10.0, 0.0, 14.0), "col": Vector3(2.1, 1.5, 2.1), "yaw": 0.35, "model": CRATE_MODEL},
		{"name": "ValleyPipe_SE", "pos": Vector3(28.0, 0.0, 18.0), "col": Vector3(5.4, 1.8, 1.4), "yaw": -0.75, "model": PIPES_MODEL},
		{"name": "ValleyGen_SW", "pos": Vector3(-26.0, 0.0, 36.0), "col": Vector3(2.8, 1.6, 1.9), "yaw": 1.4, "model": GENERATOR_MODEL},
	]
	for ip: Dictionary in industrial_props:
		map._create_static_prop_body(
			cover_root,
			ip["name"],
			ip["pos"],
			ip["col"],
			float(ip["yaw"]),
			OutpostAlphaMap.LAYER_COVER,
			ip["model"],
			ip["col"] * 1.06,
			true,
			true
		)

	if rendered:
		# Nave de transporte pousada no setor Leste-Norte (fora da área de trânsito, com colisão real)
		map._create_static_prop_body(
			cover_root,
			"ValleyDropshipLanding",
			Vector3(42.0, 0.0, -34.0),
			Vector3(7.4, 3.6, 8.6),
			-0.95,
			OutpostAlphaMap.LAYER_COVER,
			DROPSHIP_MODEL,
			Vector3(8.5, 4.2, 9.6),
			true,
			true
		)
	else:
		# Mantém o mesmo StaticBody3D no servidor headless para paridade 100% de física
		map._create_static_prop_body(
			cover_root,
			"ValleyDropshipLanding",
			Vector3(42.0, 0.0, -34.0),
			Vector3(7.4, 3.6, 8.6),
			-0.95,
			OutpostAlphaMap.LAYER_COVER,
			"",
			Vector3.ONE,
			true,
			true
		)


static func _build_valley_landmarks_and_foliage(map: OutpostAlphaMap, rendered: bool) -> void:
	var lm_root := Node3D.new()
	lm_root.name = "ValleyLandmarks"
	map.geometry_root.add_child(lm_root)

	# 4 torres de refletores industriais com física real e SpotLight3D fixo (zero OmniLight3D)
	var towers: Array[Dictionary] = [
		{"pos": Vector3(-13.0, 0.0, -13.0), "aim": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(13.0, 0.0, -13.0), "aim": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(-15.0, 0.0, 14.0), "aim": Vector3(0.0, 0.0, 0.0)},
		{"pos": Vector3(16.0, 0.0, 13.0), "aim": Vector3(0.0, 0.0, 0.0)},
	]
	for idx: int in range(towers.size()):
		var t_pos: Vector3 = towers[idx]["pos"]
		var aim_dir: Vector3 = (towers[idx]["aim"] as Vector3) - t_pos
		var yaw: float = atan2(aim_dir.x, aim_dir.z)
		var t_body: StaticBody3D = map._create_static_prop_body(
			lm_root,
			"FloodLightTower_%d" % idx,
			t_pos,
			Vector3(1.15, 5.4, 1.15),
			yaw,
			OutpostAlphaMap.LAYER_COVER,
			FLOOD_LIGHT_MODEL,
			Vector3(2.2, 6.2, 2.2),
			true,
			true
		)
		if rendered:
			var spot := SpotLight3D.new()
			spot.position = Vector3(0.0, 2.8, 0.0)
			spot.light_color = Color(1.0, 0.84, 0.62)
			spot.light_energy = 5.2
			spot.spot_range = 32.0
			spot.spot_angle = 44.0
			spot.shadow_enabled = false
			spot.rotation_degrees = Vector3(-42.0, 0.0, 0.0)
			t_body.add_child(spot)

	if not rendered:
		return

	# Vegetação esparsa de vale montanhoso ao longo das encostas e rochas (sem atrapalhar visão)
	var foliage_spots: Array[Vector3] = [
		Vector3(-42.0, 0.0, -28.0),
		Vector3(-44.0, 0.0, -6.0),
		Vector3(-39.0, 0.0, 32.0),
		Vector3(-6.0, 0.0, 44.0),
		Vector3(28.0, 0.0, 38.0),
		Vector3(46.0, 0.0, 22.0),
		Vector3(44.0, 0.0, -10.0),
		Vector3(28.0, 0.0, -40.0),
		Vector3(-22.0, 0.0, -44.0),
		Vector3(8.0, 0.0, -45.0),
	]
	for f_idx: int in range(foliage_spots.size()):
		var fp: Vector3 = foliage_spots[f_idx]
		var fh := Node3D.new()
		fh.position = fp
		lm_root.add_child(fh)
		if f_idx % 3 == 0:
			AssetSwapHelper.attach_fitted_model(fh, PINE_MODEL, Vector3(3.4, 4.8, 3.4), true, float(f_idx) * 0.9, 0.0)
		elif f_idx % 3 == 1:
			AssetSwapHelper.attach_fitted_model(fh, SHRUB_MODELS[f_idx % SHRUB_MODELS.size()], Vector3(2.2, 1.5, 2.2), true, float(f_idx) * 1.3, 0.0)
		else:
			AssetSwapHelper.attach_fitted_model(fh, TRUNK_MODEL, Vector3(2.8, 1.4, 2.8), true, float(f_idx) * 0.7, 0.0)
