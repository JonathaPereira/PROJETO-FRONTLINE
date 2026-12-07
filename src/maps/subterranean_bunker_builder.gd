class_name SubterraneanBunkerBuilder
extends RefCounted
## SP14.2 — Complexo Subterrâneo (Bunker / Laboratório de Contenção):
## Arena fechada com teto industrial estrutural, vigas, dutos de ventilação, 4 laboratórios
## com vidro blindado translúcido, corredores de estrangulamento (chokepoints), 4 comportas
## blindadas (BUNKER_GATE via is_enclosed_map=true) e recorte inteligente de teto (FPS <-> Isométrica).
## Estritamente ZERO OmniLight3D.

const BARRIER_MODEL: String = "res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
const PIPES_MODEL: String = "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"
const GENERATOR_MODEL: String = "res://assets/models/environment/portable_generator/portable_generator_1k.gltf"
const UTILITY_MODEL: String = "res://assets/models/environment/utility_box_02/utility_box_02_1k.gltf"
const CRATE_MODEL: String = "res://assets/models/environment/wooden_crate_01/wooden_crate_01_1k.gltf"
const POD_MODEL: String = "res://assets/models/environment/scifi_pod.glb"
const TERMINAL_MODEL: String = "res://assets/models/environment/relay_terminal.glb"
const CONTAINER_MODEL: String = "res://assets/models/environment/scifi_container.glb"


static func build(map: OutpostAlphaMap) -> void:
	map.static_obstacle_rects.clear()
	map.elevated_decks.clear()
	map.skybridges.clear()
	map.interior_roof_root = null
	map.map_half_extent = 46.0
	map.is_enclosed_map = true
	map.player_speed_multiplier = 1.0
	map.player_dash_cd_multiplier = 1.0
	map.enemy_speed_multiplier = 1.0
	map.core_spawn_position = Vector3.ZERO

	# 4 Comportas Blindadas Pressurizadas nas extremidades dos corredores principais
	map.enemy_spawn_points = [
		Vector3(0.0, 0.0, -39.0),
		Vector3(0.0, 0.0, 39.0),
		Vector3(-39.0, 0.0, 0.0),
		Vector3(39.0, 0.0, 0.0),
	]
	map.player_spawn_points = [
		Vector3(-5.0, 0.0, -5.0),
		Vector3(5.0, 0.0, -5.0),
		Vector3(-5.0, 0.0, 5.0),
		Vector3(5.0, 0.0, 5.0),
	]
	# 12 bases táticas nos chokepoints dos corredores, átrio central e 2 mezaninos de observação
	map.turret_pad_positions = [
		Vector3(-5.0, 0.0, -13.0),
		Vector3(5.0, 0.0, -13.0),
		Vector3(-5.0, 0.0, 13.0),
		Vector3(5.0, 0.0, 13.0),
		Vector3(0.0, 0.0, -25.0),
		Vector3(0.0, 0.0, 25.0),
		Vector3(-25.0, 0.0, 0.0),
		Vector3(25.0, 0.0, 0.0),
		Vector3(-14.5, 0.0, 14.5),
		Vector3(14.5, 0.0, -14.5),
		# 2 Mezaninos de Observação Elevados (y = 2.4)
		Vector3(-13.0, 2.4, -24.0),
		Vector3(13.0, 2.4, 24.0),
	]
	map.supply_drop_positions = [
		Vector3(-13.0, 0.0, -38.0),
		Vector3(13.0, 0.0, 38.0),
		Vector3(-38.0, 0.0, 13.0),
		Vector3(38.0, 0.0, -13.0),
		Vector3(0.0, 0.0, -32.0),
		Vector3(0.0, 0.0, 32.0),
	]
	# Mapa fechado: sem Drop Pods orbitais — WaveDirector usa BUNKER_GATE automaticamente
	map.drop_pod_landing_points = []
	map.explosive_barrel_spawn_points = [
		Vector3(-5.4, 0.0, -31.5),
		Vector3(5.4, 0.0, -31.5),
		Vector3(-5.4, 0.0, 31.5),
		Vector3(5.4, 0.0, 31.5),
		Vector3(-31.5, 0.0, -5.4),
		Vector3(-31.5, 0.0, 5.4),
		Vector3(31.5, 0.0, -5.4),
		Vector3(31.5, 0.0, 5.4),
	]

	var rendered: bool = not DisplayServer.get_name().to_lower().contains("headless")

	# Materiais arquitetônicos PBR industriais/laboratoriais
	var floor_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.36, 0.40, 0.46),
		0.18,
		0.74,
		Vector3(0.08, 0.08, 0.08)
	)
	var wall_concrete_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.28, 0.31, 0.36),
		0.18,
		0.72,
		Vector3(0.28, 0.28, 0.28)
	)
	var steel_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.18, 0.21, 0.26),
		0.82,
		0.34,
		Vector3(0.65, 0.65, 0.65)
	)
	var blue_steel_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.20, 0.26, 0.34),
		0.78,
		0.36,
		Vector3(0.55, 0.55, 0.55)
	)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.32, 0.72, 0.86, 0.26)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.metallic = 0.25
	glass_mat.roughness = 0.08
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var lab_light_mat := StandardMaterial3D.new()
	lab_light_mat.albedo_color = Color(0.86, 0.94, 1.0)
	lab_light_mat.emission_enabled = true
	lab_light_mat.emission = Color(0.76, 0.92, 1.0)
	lab_light_mat.emission_energy_multiplier = 2.4
	lab_light_mat.roughness = 0.2

	var amber_light_mat := StandardMaterial3D.new()
	amber_light_mat.albedo_color = Color(1.0, 0.62, 0.16)
	amber_light_mat.emission_enabled = true
	amber_light_mat.emission = Color(1.0, 0.54, 0.12)
	amber_light_mat.emission_energy_multiplier = 2.2
	amber_light_mat.roughness = 0.25

	# 1. Piso blindado do bunker + revestimento central do Átrio do Reator
	map._create_ground_body(floor_mat)
	if rendered:
		_build_bunker_floor_details(map, steel_mat, blue_steel_mat, lab_light_mat)

	# 2. Paredes perimetrais reforçadas de contenção (7.2m de altura)
	_build_bunker_perimeter_walls(map, wall_concrete_mat, steel_mat, amber_light_mat, rendered)

	# 3. 4 Salas de Laboratório de Contenção com vidro blindado nos 4 quadrantes (NW, NE, SW, SE)
	_build_containment_labs(map, wall_concrete_mat, steel_mat, blue_steel_mat, glass_mat, lab_light_mat, rendered)

	# 4. 2 Mezaninos de Observação Elevados (NW e SE, y=2.4) com rampas físicas
	_build_observation_mezzanine(map, "BunkerMezzanineNW", Vector3(-13.0, 0.0, -24.0), Vector2(5.6, 10.0), 2.4, Vector3(0.0, 0.0, 1.0), steel_mat, blue_steel_mat, rendered)
	_build_observation_mezzanine(map, "BunkerMezzanineSE", Vector3(13.0, 0.0, 24.0), Vector2(5.6, 10.0), 2.4, Vector3(0.0, 0.0, -1.0), steel_mat, blue_steel_mat, rendered)

	# 5. Coberturas táticas de corredor (barricadas de concreto, consoles e dutos físicos)
	_build_bunker_corridor_cover(map, rendered)

	# 6. 12 Bases de torreta + 4 Comportas Blindadas Pressurizadas (BUNKER_GATE)
	map._spawn_common_pads_and_beacons(Color(0.24, 0.86, 1.0))
	_build_bunker_bulkhead_gates(map, steel_mat, amber_light_mat, rendered)

	# 7. Teto estrutural industrial completo (vigas, dutos, painéis emissivos) com recorte automático FPS/Iso
	_build_smart_cutaway_roof(map, wall_concrete_mat, steel_mat, lab_light_mat, amber_light_mat, rendered)


static func _build_bunker_floor_details(
	map: OutpostAlphaMap, steel_mat: Material, blue_steel_mat: Material, light_mat: Material
) -> void:
	var det := Node3D.new()
	det.name = "BunkerFloorDetails"
	map.geometry_root.add_child(det)

	# Octógono central do Átrio do Reator
	var oct := MeshInstance3D.new()
	var oct_m := CylinderMesh.new()
	oct_m.top_radius = 12.2
	oct_m.bottom_radius = 12.6
	oct_m.height = 0.05
	oct_m.radial_segments = 8
	oct.mesh = oct_m
	oct.position = Vector3(0.0, 0.025, 0.0)
	oct.rotation.y = PI * 0.125
	oct.material_override = blue_steel_mat
	det.add_child(oct)

	# Passarelas metálicas rente ao piso guiando os 4 corredores até o CORE
	for axis: Dictionary in [
		{"pos": Vector3(0.0, 0.02, -26.0), "size": Vector3(5.6, 0.03, 27.0)},
		{"pos": Vector3(0.0, 0.02, 26.0), "size": Vector3(5.6, 0.03, 27.0)},
		{"pos": Vector3(-26.0, 0.02, 0.0), "size": Vector3(27.0, 0.03, 5.6)},
		{"pos": Vector3(26.0, 0.02, 0.0), "size": Vector3(27.0, 0.03, 5.6)},
	]:
		var strip := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = axis["size"]
		strip.mesh = sm
		strip.position = axis["pos"]
		strip.material_override = steel_mat
		det.add_child(strip)

	# Linhas-guia luminosas embutidas no piso do átrio (zero OmniLight3D)
	for side: float in [-1.0, 1.0]:
		for horiz: bool in [false, true]:
			var guide := MeshInstance3D.new()
			var gm := BoxMesh.new()
			gm.size = Vector3(24.0, 0.025, 0.14) if horiz else Vector3(0.14, 0.025, 24.0)
			guide.mesh = gm
			guide.position = Vector3(0.0, 0.028, side * 3.1) if horiz else Vector3(side * 3.1, 0.028, 0.0)
			guide.material_override = light_mat
			det.add_child(guide)


static func _build_bunker_perimeter_walls(
	map: OutpostAlphaMap,
	concrete_mat: Material,
	steel_mat: Material,
	amber_mat: Material,
	rendered: bool
) -> void:
	var wall_root := Node3D.new()
	wall_root.name = "BunkerPerimeterWalls"
	map.geometry_root.add_child(wall_root)

	var ext: float = map.map_half_extent
	var wall_h: float = 7.4
	var wall_defs: Array[Dictionary] = [
		{"name": "BunkerWallN", "pos": Vector3(0.0, wall_h * 0.5, -ext), "size": Vector3(ext * 2.0 + 2.0, wall_h, 2.0)},
		{"name": "BunkerWallS", "pos": Vector3(0.0, wall_h * 0.5, ext), "size": Vector3(ext * 2.0 + 2.0, wall_h, 2.0)},
		{"name": "BunkerWallW", "pos": Vector3(-ext, wall_h * 0.5, 0.0), "size": Vector3(2.0, wall_h, ext * 2.0 + 2.0)},
		{"name": "BunkerWallE", "pos": Vector3(ext, wall_h * 0.5, 0.0), "size": Vector3(2.0, wall_h, ext * 2.0 + 2.0)},
	]
	for wd: Dictionary in wall_defs:
		var body := StaticBody3D.new()
		body.name = wd["name"]
		body.position = wd["pos"]
		body.collision_layer = 1 << (OutpostAlphaMap.LAYER_WORLD_STATIC - 1)
		body.collision_mask = 0
		body.add_to_group(&"navigation_source")
		body.add_to_group(&"map_solid_prop")
		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = wd["size"]
		col.shape = box
		body.add_child(col)
		if rendered:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = wd["size"]
			mi.mesh = bm
			mi.material_override = concrete_mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(mi)
		wall_root.add_child(body)

	if not rendered:
		return

	# Pilastras estruturais de aço e faixas horizontais de iluminação arquitetônica nas paredes
	var pil_mesh: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(1.1, wall_h, 1.35), 0.12)
	for offset_v: float in [-34.0, -22.0, -10.0, 10.0, 22.0, 34.0]:
		for side: float in [-1.0, 1.0]:
			var p_ns := MeshInstance3D.new()
			p_ns.mesh = pil_mesh
			p_ns.position = Vector3(offset_v, wall_h * 0.5, side * (ext - 0.85))
			p_ns.material_override = steel_mat
			wall_root.add_child(p_ns)

			var p_ew := MeshInstance3D.new()
			p_ew.mesh = pil_mesh
			p_ew.position = Vector3(side * (ext - 0.85), wall_h * 0.5, offset_v)
			p_ew.rotation.y = PI * 0.5
			p_ew.material_override = steel_mat
			wall_root.add_child(p_ew)

	for side: float in [-1.0, 1.0]:
		var strip_ns := MeshInstance3D.new()
		var s_m := BoxMesh.new()
		s_m.size = Vector3(ext * 1.85, 0.16, 0.12)
		strip_ns.mesh = s_m
		strip_ns.position = Vector3(0.0, 5.2, side * (ext - 1.05))
		strip_ns.material_override = amber_mat
		wall_root.add_child(strip_ns)

		var strip_ew := MeshInstance3D.new()
		var s_e := BoxMesh.new()
		s_e.size = Vector3(0.12, 0.16, ext * 1.85)
		strip_ew.mesh = s_e
		strip_ew.position = Vector3(side * (ext - 1.05), 5.2, 0.0)
		strip_ew.material_override = amber_mat
		wall_root.add_child(strip_ew)


static func _build_containment_labs(
	map: OutpostAlphaMap,
	concrete_mat: Material,
	steel_mat: Material,
	blue_steel_mat: Material,
	glass_mat: Material,
	light_mat: Material,
	rendered: bool
) -> void:
	var labs_root := Node3D.new()
	labs_root.name = "ContainmentLaboratories"
	map.geometry_root.add_child(labs_root)

	# 4 Câmaras de Contenção blindadas com janelas panorâmicas de vidro reforçado nos 4 quadrantes
	var quad_defs: Array[Dictionary] = [
		{"name": "ContainmentLab_NW", "center": Vector3(-26.0, 0.0, -26.0), "size": Vector2(16.0, 16.0)},
		{"name": "ContainmentLab_NE", "center": Vector3(26.0, 0.0, -26.0), "size": Vector2(16.0, 16.0)},
		{"name": "ContainmentLab_SW", "center": Vector3(-26.0, 0.0, 26.0), "size": Vector2(16.0, 16.0)},
		{"name": "ContainmentLab_SE", "center": Vector3(26.0, 0.0, 26.0), "size": Vector2(16.0, 16.0)},
	]

	for qd: Dictionary in quad_defs:
		var c: Vector3 = qd["center"]
		var sz: Vector2 = qd["size"]
		var lab := Node3D.new()
		lab.name = qd["name"]
		lab.position = c
		lab.add_to_group(&"containment_labs")
		labs_root.add_child(lab)

		# Colisor físico sólido da sala de contenção (impede passagem e bloqueia tiros pelas janelas blindadas)
		var col_body := StaticBody3D.new()
		col_body.name = "%s_Collider" % qd["name"]
		col_body.position = Vector3(0.0, 3.6, 0.0)
		col_body.collision_layer = 1 << (OutpostAlphaMap.LAYER_WORLD_STATIC - 1)
		col_body.collision_mask = 0
		col_body.add_to_group(&"navigation_source")
		col_body.add_to_group(&"map_solid_prop")
		var shape_node := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(sz.x, 7.2, sz.y)
		shape_node.shape = box
		col_body.add_child(shape_node)
		lab.add_child(col_body)

		map.static_obstacle_rects.append(Rect2(c.x - sz.x * 0.5, c.z - sz.y * 0.5, sz.x, sz.y))

		if not rendered:
			continue

		var hx: float = sz.x * 0.5
		var hz: float = sz.y * 0.5
		# 4 Colunas de canto blindadas
		var corner_m: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(1.8, 7.2, 1.8), 0.15)
		for sx: float in [-1.0, 1.0]:
			for sz_s: float in [-1.0, 1.0]:
				var cp := MeshInstance3D.new()
				cp.mesh = corner_m
				cp.position = Vector3(sx * (hx - 0.8), 3.6, sz_s * (hz - 0.8))
				cp.material_override = concrete_mat
				lab.add_child(cp)

		# Mureta inferior (1.25m), viga superior (y=4.8..7.2) e janelas de vidro blindado nas 4 faces
		for face: int in range(4):
			var face_node := Node3D.new()
			face_node.rotation.y = float(face) * PI * 0.5
			lab.add_child(face_node)

			var sill := MeshInstance3D.new()
			sill.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(sz.x - 1.6, 1.25, 0.65), 0.06)
			sill.position = Vector3(0.0, 0.625, hz - 0.35)
			sill.material_override = blue_steel_mat
			face_node.add_child(sill)

			var header := MeshInstance3D.new()
			header.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(sz.x - 1.6, 2.35, 0.72), 0.08)
			header.position = Vector3(0.0, 5.95, hz - 0.35)
			header.material_override = concrete_mat
			face_node.add_child(header)

			var glass := MeshInstance3D.new()
			var gm := BoxMesh.new()
			gm.size = Vector3(sz.x - 2.2, 3.55, 0.10)
			glass.mesh = gm
			glass.position = Vector3(0.0, 3.02, hz - 0.35)
			glass.material_override = glass_mat
			glass.add_to_group(&"armored_containment_glass")
			face_node.add_child(glass)

			# Montantes metálicos verticais no vidro blindado
			for mx: float in [-3.4, 0.0, 3.4]:
				var mullion := MeshInstance3D.new()
				var mm := BoxMesh.new()
				mm.size = Vector3(0.22, 3.60, 0.24)
				mullion.mesh = mm
				mullion.position = Vector3(mx, 3.02, hz - 0.35)
				mullion.material_override = steel_mat
				face_node.add_child(mullion)

		# Interior visível através do vidro blindado: cápsulas de contenção, terminais, tubulações e luz fixa
		var pod_h := Node3D.new()
		pod_h.position = Vector3(0.0, 0.0, 0.0)
		lab.add_child(pod_h)
		AssetSwapHelper.attach_fitted_model(pod_h, POD_MODEL, Vector3(3.6, 4.4, 3.6), true, 0.4, 0.0)

		var term_h := Node3D.new()
		term_h.position = Vector3(-4.2, 0.0, 3.6)
		lab.add_child(term_h)
		AssetSwapHelper.attach_fitted_model(term_h, TERMINAL_MODEL, Vector3(1.8, 2.1, 1.5), true, -0.7, 0.0)

		var gen_h := Node3D.new()
		gen_h.position = Vector3(4.2, 0.0, -3.8)
		lab.add_child(gen_h)
		AssetSwapHelper.attach_fitted_model(gen_h, GENERATOR_MODEL, Vector3(2.4, 1.7, 1.8), true, 0.5, 0.0)

		var pipe_h := Node3D.new()
		pipe_h.position = Vector3(0.0, 0.0, -5.2)
		lab.add_child(pipe_h)
		AssetSwapHelper.attach_fitted_model(pipe_h, PIPES_MODEL, Vector3(6.0, 2.6, 1.4), true, 0.0, 0.0)

		var lab_lamp := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(7.5, 0.16, 1.1)
		lab_lamp.mesh = lm
		lab_lamp.position = Vector3(0.0, 5.1, 0.0)
		lab_lamp.material_override = light_mat
		lab.add_child(lab_lamp)


static func _build_observation_mezzanine(
	map: OutpostAlphaMap,
	deck_name: String,
	center: Vector3,
	deck_size: Vector2,
	height: float,
	ramp_dir: Vector3,
	steel_mat: Material,
	blue_steel_mat: Material,
	rendered: bool
) -> void:
	var root := Node3D.new()
	root.name = deck_name
	map.geometry_root.add_child(root)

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
	if rendered:
		var mi := MeshInstance3D.new()
		mi.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(deck_size.x, height, deck_size.y), 0.10)
		mi.material_override = blue_steel_mat
		body.add_child(mi)
	root.add_child(body)

	var dir_n: Vector3 = Vector3(ramp_dir.x, 0.0, ramp_dir.z).normalized()
	var ramp_run: float = 5.2
	var ramp_len: float = Vector2(ramp_run, height).length()
	var ramp_angle: float = atan2(height, ramp_run)
	var ramp_mid: Vector3 = center + dir_n * (deck_size.y * 0.5 + ramp_run * 0.5) + Vector3(0.0, height * 0.5 - 0.14, 0.0)
	var ramp_yaw: float = atan2(dir_n.x, dir_n.z)

	var r_body := StaticBody3D.new()
	r_body.name = "%s_Ramp" % deck_name
	r_body.position = ramp_mid
	r_body.rotation.y = ramp_yaw
	r_body.rotation.x = ramp_angle
	r_body.collision_layer = 1 << (OutpostAlphaMap.LAYER_WORLD_STATIC - 1)
	r_body.collision_mask = 0
	r_body.add_to_group(&"navigation_source")
	var r_col := CollisionShape3D.new()
	var r_box := BoxShape3D.new()
	r_box.size = Vector3(3.8, 0.30, ramp_len + 0.4)
	r_col.shape = r_box
	r_body.add_child(r_col)
	if rendered:
		var r_mi := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(3.8, 0.30, ramp_len + 0.4)
		r_mi.mesh = rm
		r_mi.material_override = steel_mat
		r_body.add_child(r_mi)
	root.add_child(r_body)

	map.elevated_decks.append({
		"name": deck_name,
		"center": center,
		"size": deck_size,
		"height": height,
	})


static func _build_bunker_corridor_cover(map: OutpostAlphaMap, rendered: bool) -> void:
	var cover_root := Node3D.new()
	cover_root.name = "BunkerCorridorCover"
	map.geometry_root.add_child(cover_root)

	# Barricadas de contenção e caixas industriais formando chokepoints defensivos sem obstruir rotas
	var props: Array[Dictionary] = [
		{"name": "BunkerBar_N1", "pos": Vector3(-4.2, 0.0, -19.5), "col": Vector3(3.4, 1.30, 0.90), "yaw": 0.0, "model": BARRIER_MODEL},
		{"name": "BunkerBar_S1", "pos": Vector3(4.2, 0.0, 19.5), "col": Vector3(3.4, 1.30, 0.90), "yaw": PI, "model": BARRIER_MODEL},
		{"name": "BunkerBar_W1", "pos": Vector3(-19.5, 0.0, 4.2), "col": Vector3(3.4, 1.30, 0.90), "yaw": PI * 0.5, "model": BARRIER_MODEL},
		{"name": "BunkerBar_E1", "pos": Vector3(19.5, 0.0, -4.2), "col": Vector3(3.4, 1.30, 0.90), "yaw": -PI * 0.5, "model": BARRIER_MODEL},
		{"name": "BunkerCrate_NW", "pos": Vector3(-9.5, 0.0, -9.5), "col": Vector3(2.0, 1.45, 2.0), "yaw": 0.45, "model": CRATE_MODEL},
		{"name": "BunkerCrate_NE", "pos": Vector3(9.5, 0.0, -9.5), "col": Vector3(2.0, 1.45, 2.0), "yaw": -0.45, "model": CRATE_MODEL},
		{"name": "BunkerCrate_SW", "pos": Vector3(-9.5, 0.0, 9.5), "col": Vector3(2.0, 1.45, 2.0), "yaw": -0.45, "model": CRATE_MODEL},
		{"name": "BunkerCrate_SE", "pos": Vector3(9.5, 0.0, 9.5), "col": Vector3(2.0, 1.45, 2.0), "yaw": 0.45, "model": CRATE_MODEL},
		{"name": "BunkerUtil_N", "pos": Vector3(6.2, 0.0, -35.0), "col": Vector3(2.1, 1.65, 1.6), "yaw": 0.0, "model": UTILITY_MODEL},
		{"name": "BunkerUtil_S", "pos": Vector3(-6.2, 0.0, 35.0), "col": Vector3(2.1, 1.65, 1.6), "yaw": PI, "model": UTILITY_MODEL},
		{"name": "BunkerCont_W", "pos": Vector3(-39.5, 0.0, -24.0), "col": Vector3(2.6, 2.2, 5.2), "yaw": 0.0, "model": CONTAINER_MODEL},
		{"name": "BunkerCont_E", "pos": Vector3(39.5, 0.0, 24.0), "col": Vector3(2.6, 2.2, 5.2), "yaw": PI, "model": CONTAINER_MODEL},
	]
	for p: Dictionary in props:
		map._create_static_prop_body(
			cover_root,
			p["name"],
			p["pos"],
			p["col"],
			float(p["yaw"]),
			OutpostAlphaMap.LAYER_COVER,
			p["model"] if rendered else "",
			(p["col"] as Vector3) * 1.05,
			true,
			true
		)


static func _build_bunker_bulkhead_gates(
	map: OutpostAlphaMap, steel_mat: Material, amber_mat: Material, rendered: bool
) -> void:
	var dark_cav := StandardMaterial3D.new()
	dark_cav.albedo_color = Color(0.02, 0.024, 0.032)
	dark_cav.roughness = 0.94

	for sp: Vector3 in map.enemy_spawn_points:
		var holder := Node3D.new()
		holder.name = "BunkerGateEntry_%d_%d" % [roundi(sp.x), roundi(sp.z)]
		holder.position = Vector3(sp.x, 0.0, sp.z)
		var outward := Vector3(sp.x, 0.0, sp.z).normalized()
		holder.rotation.y = atan2(-outward.x, -outward.z)
		holder.add_to_group(&"spawn_portal_entries")
		map.geometry_root.add_child(holder)

		if not rendered:
			continue

		# Comporta pressurizada recuada contra a parede do bunker (nunca bloqueia NavMesh)
		var gate_root := Node3D.new()
		gate_root.name = "BulkheadAirlock"
		gate_root.position = Vector3(0.0, 0.0, -5.2)
		holder.add_child(gate_root)

		var recess := MeshInstance3D.new()
		var rec_m := BoxMesh.new()
		rec_m.size = Vector3(6.2, 4.4, 0.35)
		recess.mesh = rec_m
		recess.position = Vector3(0.0, 2.2, -0.75)
		recess.material_override = dark_cav
		gate_root.add_child(recess)

		var blast_door := MeshInstance3D.new()
		blast_door.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(5.6, 1.35, 0.42), 0.07)
		blast_door.position = Vector3(0.0, 3.65, -0.25)
		blast_door.material_override = steel_mat
		gate_root.add_child(blast_door)

		var jamb_m: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(1.1, 4.9, 1.35), 0.10)
		for s: float in [-1.0, 1.0]:
			var jamb := MeshInstance3D.new()
			jamb.mesh = jamb_m
			jamb.position = Vector3(s * 3.35, 2.45, -0.15)
			jamb.material_override = steel_mat
			gate_root.add_child(jamb)

			var warn := MeshInstance3D.new()
			warn.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(0.24, 1.15, 0.16), 0.03)
			warn.position = Vector3(s * 3.35, 3.25, 0.56)
			warn.material_override = amber_mat
			gate_root.add_child(warn)

		var top_beam := MeshInstance3D.new()
		top_beam.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(7.9, 1.05, 1.55), 0.12)
		top_beam.position = Vector3(0.0, 5.15, -0.10)
		top_beam.material_override = steel_mat
		gate_root.add_child(top_beam)

		var header_strip := MeshInstance3D.new()
		header_strip.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(4.8, 0.14, 0.16), 0.03)
		header_strip.position = Vector3(0.0, 4.72, 0.68)
		header_strip.material_override = amber_mat
		gate_root.add_child(header_strip)


static func _build_smart_cutaway_roof(
	map: OutpostAlphaMap,
	concrete_mat: Material,
	steel_mat: Material,
	lab_light_mat: Material,
	amber_mat: Material,
	rendered: bool
) -> void:
	var roof_root := Node3D.new()
	roof_root.name = "BunkerRoofRoot"
	roof_root.add_to_group(&"interior_roof_cutaway")
	map.geometry_root.add_child(roof_root)
	map.interior_roof_root = roof_root

	if not rendered:
		return

	var span: float = map.map_half_extent * 2.0 + 2.0
	# Laje de teto fechando completamente o céu no modo FPS
	var ceiling_slab := MeshInstance3D.new()
	var cs_m := BoxMesh.new()
	cs_m.size = Vector3(span, 0.45, span)
	ceiling_slab.mesh = cs_m
	ceiling_slab.position = Vector3(0.0, 7.55, 0.0)
	ceiling_slab.material_override = concrete_mat
	ceiling_slab.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof_root.add_child(ceiling_slab)

	# Malha de vigas metálicas I-beam estruturais (X e Z)
	var beam_x_m := BoxMesh.new()
	beam_x_m.size = Vector3(span - 2.0, 0.58, 0.72)
	var beam_z_m := BoxMesh.new()
	beam_z_m.size = Vector3(0.72, 0.58, span - 2.0)
	for pos_v: float in [-32.0, -16.0, 0.0, 16.0, 32.0]:
		var bx := MeshInstance3D.new()
		bx.mesh = beam_x_m
		bx.position = Vector3(0.0, 7.02, pos_v)
		bx.material_override = steel_mat
		bx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_root.add_child(bx)

		var bz := MeshInstance3D.new()
		bz.mesh = beam_z_m
		bz.position = Vector3(pos_v, 7.02, 0.0)
		bz.material_override = steel_mat
		bz.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_root.add_child(bz)

	# Dutos de ventilação suspensos ao longo dos 4 corredores + painéis luminosos arquitetônicos fixos
	var duct_ns_m := BoxMesh.new()
	duct_ns_m.size = Vector3(1.45, 0.78, span - 6.0)
	var duct_ew_m := BoxMesh.new()
	duct_ew_m.size = Vector3(span - 6.0, 0.78, 1.45)
	for side: float in [-1.0, 1.0]:
		var d_ns := MeshInstance3D.new()
		d_ns.mesh = duct_ns_m
		d_ns.position = Vector3(side * 4.8, 6.42, 0.0)
		d_ns.material_override = steel_mat
		d_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_root.add_child(d_ns)

		var d_ew := MeshInstance3D.new()
		d_ew.mesh = duct_ew_m
		d_ew.position = Vector3(0.0, 6.42, side * 4.8)
		d_ew.material_override = steel_mat
		d_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_root.add_child(d_ew)

	# Painéis emissivos de teto (iluminação arquitetônica fixa sem OmniLight3D!)
	var panel_ns_m := BoxMesh.new()
	panel_ns_m.size = Vector3(2.8, 0.14, 6.4)
	var panel_ew_m := BoxMesh.new()
	panel_ew_m.size = Vector3(6.4, 0.14, 2.8)
	for dist_v: float in [-30.0, -18.0, 18.0, 30.0]:
		var lp_ns := MeshInstance3D.new()
		lp_ns.mesh = panel_ns_m
		lp_ns.position = Vector3(0.0, 7.22, dist_v)
		lp_ns.material_override = lab_light_mat
		lp_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_root.add_child(lp_ns)

		var lp_ew := MeshInstance3D.new()
		lp_ew.mesh = panel_ew_m
		lp_ew.position = Vector3(dist_v, 7.22, 0.0)
		lp_ew.material_override = lab_light_mat
		lp_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		roof_root.add_child(lp_ew)

	# Claraboia industrial iluminada sobre o Reator CORE
	var core_halo := MeshInstance3D.new()
	var ch_m := CylinderMesh.new()
	ch_m.top_radius = 6.2
	ch_m.bottom_radius = 6.2
	ch_m.height = 0.14
	ch_m.radial_segments = 8
	core_halo.mesh = ch_m
	core_halo.position = Vector3(0.0, 7.24, 0.0)
	core_halo.rotation.y = PI * 0.125
	core_halo.material_override = amber_mat
	core_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roof_root.add_child(core_halo)
