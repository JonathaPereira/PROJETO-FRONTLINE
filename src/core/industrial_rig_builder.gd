class_name IndustrialRigBuilder
extends RefCounted
## Construtor modular de estruturas industriais PBR de alta definição (Etapa 16 — Fase 3)
## e polimento PBR AA para soldado, armas e inimigos (sem adicionar OmniLight3D dinâmicos).


static func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


static func _make_pbr_armor(
	folder: String,
	prefix: String,
	tint: Color,
	metallic: float = 0.55,
	roughness: float = 0.45,
	uv_scale: Vector3 = Vector3(0.45, 0.45, 0.45)
) -> StandardMaterial3D:
	return AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/%s" % folder,
		prefix,
		tint,
		metallic,
		roughness,
		uv_scale
	)


static func _make_metal(albedo: Color, metallic: float = 0.85, roughness: float = 0.30) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic
	mat.roughness = roughness
	return mat


static func _make_emissive(color: Color, energy: float = 2.0, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.22
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _make_glass(tint: Color, alpha: float = 0.22) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(tint.r, tint.g, tint.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.08
	mat.metallic = 0.12
	mat.rim_enabled = true
	mat.rim = 0.45
	mat.rim_tint = 0.65
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


static func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	mat: Material,
	pos: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO,
	node_name: String = ""
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


static func _hide_legacy_core_nodes(core_node: Node3D) -> void:
	for n_name: String in [
		"Pedestal", "StrutNE", "StrutNW", "StrutSE", "StrutSW",
		"CoreCrystal", "RingUpper", "RingLower",
	]:
		var n := core_node.get_node_or_null(n_name) as Node3D
		if n != null:
			n.visible = false


static func build_core_reactor(core_node: Node3D) -> Dictionary:
	if core_node == null or _is_headless():
		return {}

	var inbox_path: String = InboxAssetLoader.find_model_override(&"core", ["core_reactor", "core", "reactor"], true)
	if not inbox_path.is_empty():
		_hide_legacy_core_nodes(core_node)
		AssetSwapHelper.attach_fitted_model(core_node, inbox_path, Vector3(4.4, 4.6, 4.4), true, 0.0, 0.0, false, true)
		return {}

	_hide_legacy_core_nodes(core_node)

	var root := Node3D.new()
	root.name = "CoreReactorPBR"
	core_node.add_child(root)

	var mat_concrete: StandardMaterial3D = _make_pbr_armor("brushed_concrete_03", "brushed_concrete_03", Color(0.55, 0.58, 0.62), 0.12, 0.78, Vector3(0.9, 0.9, 0.9))
	var mat_armor: StandardMaterial3D = _make_pbr_armor("blue_metal_plate", "blue_metal_plate", Color(0.24, 0.29, 0.36), 0.72, 0.38, Vector3(2.2, 2.2, 2.2))
	var mat_olive_steel: StandardMaterial3D = _make_pbr_armor("container_side", "container_side", Color(0.28, 0.32, 0.35), 0.64, 0.44, Vector3(1.6, 1.6, 1.6))
	var mat_gunmetal: StandardMaterial3D = _make_metal(Color(0.16, 0.18, 0.21), 0.88, 0.28)
	var mat_chrome: StandardMaterial3D = _make_metal(Color(0.66, 0.71, 0.76), 0.94, 0.18)
	var mat_glass: StandardMaterial3D = _make_glass(Color(0.58, 0.92, 1.0), 0.20)

	var mat_energy_col: StandardMaterial3D = _make_emissive(Color(0.18, 0.86, 1.0), 1.65, 0.84)
	var mat_energy_fil: StandardMaterial3D = _make_emissive(Color(0.45, 0.96, 1.0), 2.35, 1.0)
	var mat_beacon: StandardMaterial3D = _make_emissive(Color(0.18, 0.86, 1.0), 1.85, 1.0)
	var state_mats: Array[StandardMaterial3D] = [mat_energy_col, mat_energy_fil, mat_beacon]

	# 1. Base octogonal escalonada de concreto armado + anel de blindagem
	var plinth := CylinderMesh.new()
	plinth.top_radius = 2.24
	plinth.bottom_radius = 2.58
	plinth.height = 0.46
	plinth.radial_segments = 8
	_add_mesh(root, plinth, mat_concrete, Vector3(0.0, 0.23, 0.0), Vector3.ZERO, "BasePlinth")

	var armor_deck := CylinderMesh.new()
	armor_deck.top_radius = 1.92
	armor_deck.bottom_radius = 2.16
	armor_deck.height = 0.34
	armor_deck.radial_segments = 12
	_add_mesh(root, armor_deck, mat_armor, Vector3(0.0, 0.60, 0.0), Vector3.ZERO, "ArmorDeck")

	# 8 contrafortes radiais + 4 baterias auxiliares na base
	var buttress_mesh := BoxMesh.new()
	buttress_mesh.size = Vector3(0.32, 0.56, 0.68)
	for i: int in range(8):
		var ang: float = TAU * float(i) / 8.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(root, buttress_mesh, mat_gunmetal, dir * 2.02 + Vector3(0.0, 0.40, 0.0), Vector3(14.0, rad_to_deg(ang), 0.0))

	var cell_mesh := BoxMesh.new()
	cell_mesh.size = Vector3(0.56, 0.48, 0.44)
	var cell_strip := BoxMesh.new()
	cell_strip.size = Vector3(0.42, 0.09, 0.06)
	for i: int in range(4):
		var ang: float = TAU * float(i) / 4.0 + PI * 0.25
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(root, cell_mesh, mat_olive_steel, dir * 1.92 + Vector3(0.0, 0.52, 0.0), Vector3(0.0, rad_to_deg(ang), 0.0))
		_add_mesh(root, cell_strip, mat_beacon, dir * 2.16 + Vector3(0.0, 0.54, 0.0), Vector3(0.0, rad_to_deg(ang), 0.0))

	# 2. Flanges inferior e superior da câmara de contenção
	var flange_mesh := CylinderMesh.new()
	flange_mesh.top_radius = 1.46
	flange_mesh.bottom_radius = 1.56
	flange_mesh.height = 0.24
	flange_mesh.radial_segments = 24
	_add_mesh(root, flange_mesh, mat_gunmetal, Vector3(0.0, 0.86, 0.0), Vector3.ZERO, "LowerFlange")
	_add_mesh(root, flange_mesh, mat_gunmetal, Vector3(0.0, 3.38, 0.0), Vector3(180.0, 0.0, 0.0), "UpperFlange")

	var bolt_pin := CylinderMesh.new()
	bolt_pin.top_radius = 0.045
	bolt_pin.bottom_radius = 0.045
	bolt_pin.height = 0.08
	bolt_pin.radial_segments = 8
	for i: int in range(12):
		var ang: float = TAU * float(i) / 12.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(root, bolt_pin, mat_chrome, dir * 1.44 + Vector3(0.0, 0.98, 0.0))
		_add_mesh(root, bolt_pin, mat_chrome, dir * 1.44 + Vector3(0.0, 3.26, 0.0))

	var trim_ring := TorusMesh.new()
	trim_ring.inner_radius = 1.32
	trim_ring.outer_radius = 1.42
	_add_mesh(root, trim_ring, mat_beacon, Vector3(0.0, 0.99, 0.0))
	_add_mesh(root, trim_ring, mat_beacon, Vector3(0.0, 3.25, 0.0))

	# 3. Cilindro de vidro blindado + coluna de energia + filamento central
	var glass_cyl := CylinderMesh.new()
	glass_cyl.top_radius = 1.24
	glass_cyl.bottom_radius = 1.24
	glass_cyl.height = 2.34
	glass_cyl.radial_segments = 24
	_add_mesh(root, glass_cyl, mat_glass, Vector3(0.0, 2.12, 0.0), Vector3.ZERO, "ContainmentGlass")

	var col_mesh := CylinderMesh.new()
	col_mesh.top_radius = 0.64
	col_mesh.bottom_radius = 0.68
	col_mesh.height = 2.30
	col_mesh.radial_segments = 20
	var energy_col := _add_mesh(root, col_mesh, mat_energy_col, Vector3(0.0, 2.12, 0.0), Vector3.ZERO, "EnergyColumn")

	var fil_mesh := CylinderMesh.new()
	fil_mesh.top_radius = 0.26
	fil_mesh.bottom_radius = 0.30
	fil_mesh.height = 2.26
	fil_mesh.radial_segments = 16
	var energy_fil := _add_mesh(root, fil_mesh, mat_energy_fil, Vector3(0.0, 2.12, 0.0), Vector3.ZERO, "EnergyFilament")

	# 4. Dois anéis magnéticos contrarrotativos com bobinas emissivas
	var r_up := Node3D.new()
	r_up.name = "ReactorRingUpper"
	r_up.position = Vector3(0.0, 2.68, 0.0)
	root.add_child(r_up)

	var r_low := Node3D.new()
	r_low.name = "ReactorRingLower"
	r_low.position = Vector3(0.0, 1.56, 0.0)
	root.add_child(r_low)

	var mag_torus := TorusMesh.new()
	mag_torus.inner_radius = 0.92
	mag_torus.outer_radius = 1.12
	var coil_box := BoxMesh.new()
	coil_box.size = Vector3(0.24, 0.20, 0.30)
	var coil_tip := BoxMesh.new()
	coil_tip.size = Vector3(0.12, 0.10, 0.08)

	for ring_node: Node3D in [r_up, r_low]:
		_add_mesh(ring_node, mag_torus, mat_gunmetal)
		for c_idx: int in range(4):
			var c_ang: float = TAU * float(c_idx) / 4.0
			var c_dir := Vector3(sin(c_ang), 0.0, cos(c_ang))
			_add_mesh(ring_node, coil_box, mat_armor, c_dir * 1.02, Vector3(0.0, rad_to_deg(c_ang), 0.0))
			_add_mesh(ring_node, coil_tip, mat_beacon, c_dir * 1.18, Vector3(0.0, rad_to_deg(c_ang), 0.0))

	# 5. Quatro pilares externos da gaiola + pistões hidráulicos cromados
	var pillar_mesh := BoxMesh.new()
	pillar_mesh.size = Vector3(0.32, 2.74, 0.42)
	var piston_mesh := CylinderMesh.new()
	piston_mesh.top_radius = 0.065
	piston_mesh.bottom_radius = 0.075
	piston_mesh.height = 2.48
	piston_mesh.radial_segments = 10
	for i: int in range(4):
		var ang: float = TAU * float(i) / 4.0 + PI * 0.25
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(root, pillar_mesh, mat_armor, dir * 1.54 + Vector3(0.0, 2.12, 0.0), Vector3(0.0, rad_to_deg(ang), 0.0))
		_add_mesh(root, piston_mesh, mat_chrome, dir * 1.36 + Vector3(0.0, 2.12, 0.0))

	# 6. Coroa superior blindada com exaustor e beacons de status
	var cap_mesh := CylinderMesh.new()
	cap_mesh.top_radius = 1.12
	cap_mesh.bottom_radius = 1.66
	cap_mesh.height = 0.46
	cap_mesh.radial_segments = 8
	_add_mesh(root, cap_mesh, mat_armor, Vector3(0.0, 3.72, 0.0), Vector3.ZERO, "TopCrown")

	var vent_mesh := CylinderMesh.new()
	vent_mesh.top_radius = 0.68
	vent_mesh.bottom_radius = 0.78
	vent_mesh.height = 0.24
	vent_mesh.radial_segments = 16
	_add_mesh(root, vent_mesh, mat_gunmetal, Vector3(0.0, 4.02, 0.0), Vector3.ZERO, "ExhaustVent")

	var cap_beacon := BoxMesh.new()
	cap_beacon.size = Vector3(0.20, 0.10, 0.20)
	for i: int in range(4):
		var ang: float = TAU * float(i) / 4.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(root, cap_beacon, mat_beacon, dir * 1.15 + Vector3(0.0, 3.94, 0.0), Vector3(0.0, rad_to_deg(ang), 0.0))

	return {
		"root": root,
		"energy_column": energy_col,
		"energy_filament": energy_fil,
		"ring_upper": r_up,
		"ring_lower": r_low,
		"state_mats": state_mats,
	}


static func get_tier_accent_color(sid: StringName, level: int) -> Dictionary:
	var lvl: int = clampi(level, 1, 5)
	if sid == &"freeze_turret":
		var cryo_cols: Array[Color] = [
			Color(0.22, 0.86, 1.0),
			Color(0.28, 0.90, 1.0),
			Color(0.36, 0.93, 1.0),
			Color(0.45, 0.95, 1.0),
			Color(0.55, 0.96, 1.0),
		]
		var cryo_e: Array[float] = [1.45, 1.55, 1.70, 1.82, 1.95]
		return {"color": cryo_cols[lvl - 1], "energy": cryo_e[lvl - 1]}
	var cols: Array[Color] = [
		Color(0.20, 0.86, 1.0),
		Color(0.32, 0.92, 1.0),
		Color(0.45, 0.95, 1.0),
		Color(0.92, 0.72, 0.28),
		Color(1.00, 0.64, 0.20),
	]
	var energies: Array[float] = [1.40, 1.60, 1.75, 1.85, 2.05]
	return {"color": cols[lvl - 1], "energy": energies[lvl - 1]}


static var _pipe_sleeve: Mesh


static func _get_pipe_sleeve() -> Mesh:
	if _pipe_sleeve == null:
		var kit := load("res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf") as PackedScene
		var pieces := kit.instantiate()
		var pipe := pieces.get_node("modular_industrial_pipes_01_pipe01") as MeshInstance3D
		_pipe_sleeve = pipe.mesh
		pieces.free()
	return _pipe_sleeve


static func build_turret_assembly(structure: DefenseStructure, sid: StringName) -> Dictionary:
	if structure == null or structure.turret_head == null or _is_headless():
		return {}

	var inbox_path: String = InboxAssetLoader.find_model_override(
		&"turrets",
		[String(sid), String(sid).replace("_turret", "")],
		false
	)
	var old_base := structure.get_node_or_null("BaseMesh") as Node3D
	if old_base != null:
		old_base.visible = false

	for ch: Node in structure.turret_head.get_children():
		if ch is MeshInstance3D and ch.name != "CryoCrystalOrbit":
			(ch as MeshInstance3D).visible = false

	var mat_concrete: StandardMaterial3D = _make_pbr_armor("brushed_concrete_03", "brushed_concrete_03", Color(0.32, 0.35, 0.38), 0.12, 0.84, Vector3(1.1, 1.1, 1.1))
	var mat_armor_blue: StandardMaterial3D = _make_pbr_armor("blue_metal_plate", "blue_metal_plate", Color(0.20, 0.24, 0.28), 0.72, 0.42, Vector3(2.4, 2.4, 2.4))
	var mat_armor_olive: StandardMaterial3D = _make_pbr_armor("container_side", "container_side", Color(0.24, 0.28, 0.25), 0.66, 0.46, Vector3(1.8, 1.8, 1.8))
	var mat_gunmetal: StandardMaterial3D = _make_metal(Color(0.21, 0.24, 0.28), 0.76, 0.42)
	var mat_barrel_steel: StandardMaterial3D = _make_metal(Color(0.10, 0.11, 0.13), 0.92, 0.26)
	var mat_chrome: StandardMaterial3D = _make_metal(Color(0.62, 0.67, 0.72), 0.94, 0.20)
	var mat_titanium_trim: StandardMaterial3D = _make_metal(Color(0.48, 0.42, 0.32), 0.88, 0.28)

	# Pedestal industrial compartilhado entre todas as torretas
	var pedestal := Node3D.new()
	pedestal.name = "TurretPedestalPBR"
	structure.add_child(pedestal)

	var is_cannon: bool = (sid == &"cannon_turret")
	var pad_scale: float = 1.15 if is_cannon else 1.0

	var p_base := CylinderMesh.new()
	p_base.top_radius = 0.86 * pad_scale
	p_base.bottom_radius = 1.06 * pad_scale
	p_base.height = 0.36
	p_base.radial_segments = 8
	_add_mesh(pedestal, p_base, mat_concrete, Vector3(0.0, 0.18, 0.0))

	var foot_mesh := BoxMesh.new()
	foot_mesh.size = Vector3(0.28 * pad_scale, 0.30, 0.44 * pad_scale)
	for i: int in range(4):
		var ang: float = TAU * float(i) / 4.0 + PI * 0.25
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(pedestal, foot_mesh, mat_gunmetal, dir * (0.94 * pad_scale) + Vector3(0.0, 0.18, 0.0), Vector3(12.0, rad_to_deg(ang), 0.0))

	var bolt_lug := CylinderMesh.new()
	bolt_lug.top_radius = 0.045 * pad_scale
	bolt_lug.bottom_radius = 0.055 * pad_scale
	bolt_lug.height = 0.09
	bolt_lug.radial_segments = 8
	for i: int in range(8):
		var ang: float = TAU * float(i) / 8.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(pedestal, bolt_lug, mat_chrome, dir * (0.76 * pad_scale) + Vector3(0.0, 0.38, 0.0))

	var p_mid := CylinderMesh.new()
	p_mid.top_radius = 0.60 * pad_scale
	p_mid.bottom_radius = 0.78 * pad_scale
	p_mid.height = 0.44
	p_mid.radial_segments = 16
	_add_mesh(pedestal, p_mid, mat_armor_blue, Vector3(0.0, 0.56, 0.0))

	var swivel := CylinderMesh.new()
	swivel.top_radius = 0.52 * pad_scale
	swivel.bottom_radius = 0.54 * pad_scale
	swivel.height = 0.20
	swivel.radial_segments = 24
	_add_mesh(pedestal, swivel, mat_gunmetal, Vector3(0.0, 0.88, 0.0))

	var collar := CylinderMesh.new()
	collar.top_radius = 0.36 * pad_scale
	collar.bottom_radius = 0.40 * pad_scale
	collar.height = 0.16
	collar.radial_segments = 18
	_add_mesh(pedestal, collar, mat_chrome, Vector3(0.0, 1.04, 0.0))

	# Cabeça específica da classe
	var head_pbr := Node3D.new()
	head_pbr.name = "TurretHeadPBR"
	structure.turret_head.add_child(head_pbr)

	var barrel_group := Node3D.new()
	barrel_group.name = "BarrelGroup"
	head_pbr.add_child(barrel_group)

	# Subgrupos progressivos de evolução estética Nv 2 -> Nv 5 (ocultos no Nv 1)
	var pedestal_t2 := Node3D.new()
	pedestal_t2.name = "PedestalTier2"
	pedestal_t2.visible = false
	pedestal.add_child(pedestal_t2)

	var head_t2 := Node3D.new()
	head_t2.name = "Tier2Armor"
	head_t2.visible = false
	head_pbr.add_child(head_t2)

	var head_t3 := Node3D.new()
	head_t3.name = "Tier3Weaponry"
	head_t3.visible = false
	head_pbr.add_child(head_t3)

	var barrel_t3 := Node3D.new()
	barrel_t3.name = "BarrelTier3"
	barrel_t3.visible = false
	barrel_group.add_child(barrel_t3)

	var head_t4 := Node3D.new()
	head_t4.name = "Tier4ReactorRadar"
	head_t4.visible = false
	head_pbr.add_child(head_t4)

	var head_t5 := Node3D.new()
	head_t5.name = "Tier5Elite"
	head_t5.visible = false
	head_pbr.add_child(head_t5)

	var barrel_t5 := Node3D.new()
	barrel_t5.name = "BarrelTier5"
	barrel_t5.visible = false
	barrel_group.add_child(barrel_t5)

	# Nível 2 base: 4 pistões hidráulicos de reforço no pedestal + filete embutido de nível
	var init_tier: Dictionary = get_tier_accent_color(sid, 1)
	var mat_tier_glow: StandardMaterial3D = _make_emissive(init_tier["color"] as Color, float(init_tier["energy"]))
	var strut_cyl := CylinderMesh.new()
	strut_cyl.top_radius = 0.068 * pad_scale
	strut_cyl.bottom_radius = 0.082 * pad_scale
	strut_cyl.height = 0.54
	strut_cyl.radial_segments = 10
	for i: int in range(4):
		var ang: float = TAU * float(i) / 4.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		_add_mesh(pedestal_t2, strut_cyl, mat_chrome, dir * (0.76 * pad_scale) + Vector3(0.0, 0.44, 0.0), Vector3(-22.0, rad_to_deg(ang), 0.0))

	var ped_ring := TorusMesh.new()
	ped_ring.inner_radius = 0.54 * pad_scale
	ped_ring.outer_radius = 0.60 * pad_scale
	_add_mesh(pedestal_t2, ped_ring, mat_tier_glow, Vector3(0.0, 0.78, 0.0))

	var optic_mat: StandardMaterial3D = _make_emissive(Color(0.20, 0.92, 1.0), 1.95)
	var tier_mats: Array[StandardMaterial3D] = [mat_tier_glow]
	var radar_dish: Node3D = null
	var tier5_orbit: Node3D = null
	var tip_material := mat_barrel_steel.duplicate() as StandardMaterial3D
	tip_material.emission_enabled = true
	tip_material.emission = Color(0.93, 0.29, 0.065)
	tip_material.emission_energy_multiplier = 0.0
	var muzzle_z: float = 1.48

	if sid == &"auto_turret":
		muzzle_z = 1.62
		# Cúpula cilíndrica-chanfrada estilo mockup + placas blindadas laterais
		var hull_core := CylinderMesh.new()
		hull_core.top_radius = 0.44
		hull_core.bottom_radius = 0.50
		hull_core.height = 0.48
		hull_core.radial_segments = 14
		_add_mesh(head_pbr, hull_core, mat_armor_blue, Vector3(0.0, 0.05, -0.06))

		var hull_top := BoxMesh.new()
		hull_top.size = Vector3(0.76, 0.34, 0.98)
		_add_mesh(head_pbr, hull_top, mat_armor_olive, Vector3(0.0, 0.14, -0.06))

		var cheek := BoxMesh.new()
		cheek.size = Vector3(0.68, 0.24, 0.38)
		_add_mesh(head_pbr, cheek, mat_gunmetal, Vector3(0.0, 0.16, 0.36), Vector3(16.0, 0.0, 0.0))

		# Tambor de munição lateral esquerda + calha metálica
		var ammo := CylinderMesh.new()
		ammo.top_radius = 0.22
		ammo.bottom_radius = 0.22
		ammo.height = 0.46
		ammo.radial_segments = 12
		_add_mesh(head_pbr, ammo, mat_armor_olive, Vector3(-0.56, 0.02, -0.04), Vector3(90.0, 0.0, 0.0))
		var feed := BoxMesh.new()
		feed.size = Vector3(0.22, 0.12, 0.24)
		_add_mesh(head_pbr, feed, mat_chrome, Vector3(-0.38, 0.08, 0.02))

		# Módulo óptico panorâmico superior direito com lente ciano icônica do mockup
		var sensor_box := BoxMesh.new()
		sensor_box.size = Vector3(0.28, 0.24, 0.38)
		_add_mesh(head_pbr, sensor_box, mat_gunmetal, Vector3(0.26, 0.38, 0.16))
		var sensor_hood := BoxMesh.new()
		sensor_hood.size = Vector3(0.32, 0.06, 0.44)
		_add_mesh(head_pbr, sensor_hood, mat_armor_blue, Vector3(0.26, 0.51, 0.18))
		var lens_cyl := CylinderMesh.new()
		lens_cyl.top_radius = 0.092
		lens_cyl.bottom_radius = 0.092
		lens_cyl.height = 0.08
		lens_cyl.radial_segments = 16
		_add_mesh(head_pbr, lens_cyl, optic_mat, Vector3(0.26, 0.38, 0.36), Vector3(90.0, 0.0, 0.0))

		# Radiadores traseiros chanfrados
		var vent := BoxMesh.new()
		vent.size = Vector3(0.64, 0.26, 0.26)
		_add_mesh(head_pbr, vent, mat_gunmetal, Vector3(0.0, 0.12, -0.62))

		# Grupo de canos duplos usinados com jaquetas e freio de boca (recua no disparo)
		var shroud := CylinderMesh.new()
		shroud.top_radius = 0.22
		shroud.bottom_radius = 0.26
		shroud.height = 0.48
		shroud.radial_segments = 12
		_add_mesh(barrel_group, shroud, mat_gunmetal, Vector3(0.0, 0.04, 0.62), Vector3(90.0, 0.0, 0.0))

		var b_cyl := CylinderMesh.new()
		b_cyl.top_radius = 0.052
		b_cyl.bottom_radius = 0.064
		b_cyl.height = 1.14
		b_cyl.radial_segments = 14
		var jacket_cyl := CylinderMesh.new()
		jacket_cyl.top_radius = 0.082
		jacket_cyl.bottom_radius = 0.082
		jacket_cyl.height = 0.52
		jacket_cyl.radial_segments = 12
		var muzzle_cyl := CylinderMesh.new()
		muzzle_cyl.top_radius = 0.072
		muzzle_cyl.bottom_radius = 0.065
		muzzle_cyl.height = 0.15
		muzzle_cyl.radial_segments = 12

		for sx: float in [-0.15, 0.15]:
			_add_mesh(barrel_group, b_cyl, mat_barrel_steel, Vector3(sx, 0.04, 0.98), Vector3(90.0, 0.0, 0.0))
			_add_mesh(barrel_group, _get_pipe_sleeve(), null, Vector3(sx, 0.04, 0.80), Vector3(90.0, 0.0, 0.0)).scale = Vector3(0.79, 0.78, 0.79)
			_add_mesh(barrel_group, muzzle_cyl, tip_material, Vector3(sx, 0.04, 1.54), Vector3(90.0, 0.0, 0.0))

		var clamp_bar := CylinderMesh.new()
		clamp_bar.top_radius = 0.23
		clamp_bar.bottom_radius = 0.23
		clamp_bar.height = 0.12
		clamp_bar.radial_segments = 14
		_add_mesh(barrel_group, clamp_bar, mat_armor_blue, Vector3(0.0, 0.04, 1.18), Vector3(90.0, 0.0, 0.0))

		# --- AUTO_TURRET TIER 2: Escudo frontal + placas laterais chanfradas ---
		var side_plate := BoxMesh.new()
		side_plate.size = Vector3(0.14, 0.40, 0.92)
		for sx: float in [-0.50, 0.50]:
			_add_mesh(head_t2, side_plate, mat_armor_blue, Vector3(sx, 0.10, -0.02), Vector3(0.0, 0.0, -14.0 if sx < 0.0 else 14.0))
		var g_shield := BoxMesh.new()
		g_shield.size = Vector3(0.92, 0.40, 0.12)
		_add_mesh(head_t2, g_shield, mat_gunmetal, Vector3(0.0, 0.14, 0.48), Vector3(-16.0, 0.0, 0.0))
		var shield_strip := BoxMesh.new()
		shield_strip.size = Vector3(0.76, 0.045, 0.14)
		_add_mesh(head_t2, shield_strip, mat_tier_glow, Vector3(0.0, 0.28, 0.46), Vector3(-16.0, 0.0, 0.0))

		# --- AUTO_TURRET TIER 3: 3º cano superior + 2º tambor lateral + anel rotativo ---
		_add_mesh(barrel_t3, b_cyl, mat_barrel_steel, Vector3(0.0, 0.20, 1.04), Vector3(90.0, 0.0, 0.0))
		_add_mesh(barrel_t3, jacket_cyl, mat_gunmetal, Vector3(0.0, 0.20, 0.76), Vector3(90.0, 0.0, 0.0))
		_add_mesh(barrel_t3, muzzle_cyl, mat_titanium_trim, Vector3(0.0, 0.20, 1.60), Vector3(90.0, 0.0, 0.0))
		_add_mesh(head_t3, ammo, mat_armor_olive, Vector3(0.60, 0.04, -0.04), Vector3(90.0, 0.0, 0.0))
		_add_mesh(head_t3, feed, mat_chrome, Vector3(0.42, 0.09, 0.04))

		# --- AUTO_TURRET TIER 4: Reator traseiro blindado + Radar tático giratório ---
		var reactor_pod := BoxMesh.new()
		reactor_pod.size = Vector3(0.70, 0.36, 0.38)
		_add_mesh(head_t4, reactor_pod, mat_gunmetal, Vector3(0.0, 0.16, -0.78))
		var core_glow := CylinderMesh.new()
		core_glow.top_radius = 0.08
		core_glow.bottom_radius = 0.08
		core_glow.height = 0.46
		core_glow.radial_segments = 14
		_add_mesh(head_t4, core_glow, mat_tier_glow, Vector3(0.0, 0.20, -0.82), Vector3(0.0, 0.0, 90.0))

		radar_dish = Node3D.new()
		radar_dish.name = "TurretRadarT4"
		radar_dish.position = Vector3(-0.24, 0.44, -0.34)
		head_t4.add_child(radar_dish)
		var mast := CylinderMesh.new()
		mast.top_radius = 0.042
		mast.bottom_radius = 0.056
		mast.height = 0.32
		_add_mesh(radar_dish, mast, mat_chrome, Vector3(0.0, 0.14, 0.0))
		var dish := BoxMesh.new()
		dish.size = Vector3(0.44, 0.16, 0.09)
		_add_mesh(radar_dish, dish, mat_armor_blue, Vector3(0.0, 0.30, 0.0), Vector3(-18.0, 0.0, 0.0))
		var dish_tip := BoxMesh.new()
		dish_tip.size = Vector3(0.38, 0.04, 0.11)
		_add_mesh(radar_dish, dish_tip, mat_tier_glow, Vector3(0.0, 0.32, 0.04))

		# --- AUTO_TURRET TIER 5: Quad-Autocannon Apex + Estabilizadores táticos de aço/titânio ---
		_add_mesh(barrel_t5, b_cyl, mat_barrel_steel, Vector3(0.0, -0.12, 1.02), Vector3(90.0, 0.0, 0.0))
		_add_mesh(barrel_t5, muzzle_cyl, mat_titanium_trim, Vector3(0.0, -0.12, 1.56), Vector3(90.0, 0.0, 0.0))
		var barrel_ring := TorusMesh.new()
		barrel_ring.inner_radius = 0.24
		barrel_ring.outer_radius = 0.29
		_add_mesh(barrel_t5, barrel_ring, mat_titanium_trim, Vector3(0.0, 0.04, 1.32), Vector3(90.0, 0.0, 0.0))
		var side_wing := BoxMesh.new()
		side_wing.size = Vector3(0.24, 0.18, 0.62)
		for sx: float in [-0.62, 0.62]:
			_add_mesh(head_t5, side_wing, mat_gunmetal, Vector3(sx, 0.34, -0.12))
			_add_mesh(head_t5, shield_strip, mat_tier_glow, Vector3(sx * 1.04, 0.36, 0.18), Vector3.ZERO)
		var trim_rail := BoxMesh.new()
		trim_rail.size = Vector3(0.96, 0.08, 0.44)
		_add_mesh(head_t5, trim_rail, mat_titanium_trim, Vector3(0.0, 0.34, -0.22))

	elif sid == &"cannon_turret":
		muzzle_z = 1.98
		# Carapaça baixa e chanfrada em aço oliva-grafite + mantlet pesado
		var hull := BoxMesh.new()
		hull.size = Vector3(1.16, 0.58, 1.38)
		_add_mesh(head_pbr, hull, mat_armor_olive, Vector3(0.0, 0.04, -0.06))

		var roof_plate := BoxMesh.new()
		roof_plate.size = Vector3(0.94, 0.20, 1.06)
		_add_mesh(head_pbr, roof_plate, mat_armor_blue, Vector3(0.0, 0.40, -0.08))

		var bustle := BoxMesh.new()
		bustle.size = Vector3(1.04, 0.46, 0.46)
		_add_mesh(head_pbr, bustle, mat_gunmetal, Vector3(0.0, 0.12, -0.82))

		# Mantlet frontal inclinado
		var mantlet := BoxMesh.new()
		mantlet.size = Vector3(0.88, 0.42, 0.34)
		_add_mesh(head_pbr, mantlet, mat_gunmetal, Vector3(0.0, 0.08, 0.66), Vector3(14.0, 0.0, 0.0))

		# Torreta óptica panorâmica superior estilo mockup com lente ciano brilhante
		var cup_pod := CylinderMesh.new()
		cup_pod.top_radius = 0.26
		cup_pod.bottom_radius = 0.30
		cup_pod.height = 0.26
		cup_pod.radial_segments = 14
		_add_mesh(head_pbr, cup_pod, mat_gunmetal, Vector3(0.0, 0.60, 0.18))
		var visor := CylinderMesh.new()
		visor.top_radius = 0.115
		visor.bottom_radius = 0.115
		visor.height = 0.09
		visor.radial_segments = 16
		_add_mesh(head_pbr, visor, optic_mat, Vector3(0.0, 0.60, 0.42), Vector3(90.0, 0.0, 0.0))

		# 2 amortecedores hidráulicos laterais
		var hydro := CylinderMesh.new()
		hydro.top_radius = 0.072
		hydro.bottom_radius = 0.082
		hydro.height = 0.72
		hydro.radial_segments = 12
		for sx: float in [-0.64, 0.64]:
			_add_mesh(head_pbr, hydro, mat_chrome, Vector3(sx, 0.04, 0.22), Vector3(90.0, 0.0, 0.0))

		# Grupo de canos gêmeos pesados + freios de boca fendidos (recua forte)
		var main_barrel := CylinderMesh.new()
		main_barrel.top_radius = 0.110
		main_barrel.bottom_radius = 0.140
		main_barrel.height = 1.48
		main_barrel.radial_segments = 16
		var collar_b := CylinderMesh.new()
		collar_b.top_radius = 0.160
		collar_b.bottom_radius = 0.170
		collar_b.height = 0.44
		collar_b.radial_segments = 16
		var brake := FPSViewmodelBuilder.make_lathe_hollow_mesh(
			[Vector2(0.115, -0.13), Vector2(0.146, -0.09), Vector2(0.146, 0.09), Vector2(0.133, 0.12)],
			[Vector2(0.081, -0.13), Vector2(0.082, -0.09), Vector2(0.082, 0.09), Vector2(0.088, 0.12)], 48)


		for sx: float in [-0.24, 0.24]:
			_add_mesh(barrel_group, main_barrel, mat_barrel_steel, Vector3(sx, 0.06, 1.20), Vector3(90.0, 0.0, 0.0))
			_add_mesh(barrel_group, _get_pipe_sleeve(), null, Vector3(sx, 0.06, 1.18), Vector3(90.0, 0.0, 0.0)).scale = Vector3(1.35, 1.15, 1.35)
			_add_mesh(barrel_group, brake, tip_material, Vector3(sx, 0.06, 1.90))

		# --- CANNON_TURRET TIER 2: Saias blindadas ERA + mantlet pesado ---
		var cheek_arm := BoxMesh.new()
		cheek_arm.size = Vector3(0.22, 0.54, 1.30)
		for sx: float in [-0.72, 0.72]:
			_add_mesh(head_t2, cheek_arm, mat_armor_blue, Vector3(sx, 0.08, -0.04), Vector3(0.0, 0.0, -12.0 if sx < 0.0 else 12.0))
		var front_plow := BoxMesh.new()
		front_plow.size = Vector3(1.30, 0.30, 0.16)
		_add_mesh(head_t2, front_plow, mat_gunmetal, Vector3(0.0, -0.14, 0.74), Vector3(20.0, 0.0, 0.0))

		# --- CANNON_TURRET TIER 3: 2 Pods de Foguetes blindados escuros ---
		var pod_box := BoxMesh.new()
		pod_box.size = Vector3(0.36, 0.36, 0.66)
		var rocket_tip := CylinderMesh.new()
		rocket_tip.top_radius = 0.052
		rocket_tip.bottom_radius = 0.052
		rocket_tip.height = 0.08
		rocket_tip.radial_segments = 10
		for sx: float in [-0.88, 0.88]:
			_add_mesh(head_t3, pod_box, mat_gunmetal, Vector3(sx, 0.30, -0.12))
			for rx: float in [-0.085, 0.085]:
				for ry: float in [-0.075, 0.075]:
					_add_mesh(head_t3, rocket_tip, mat_titanium_trim, Vector3(sx + rx, 0.30 + ry, 0.22), Vector3(90.0, 0.0, 0.0))

		# --- CANNON_TURRET TIER 4: Reator traseiro ampliado + Radar de Artilharia ---
		var c_reactor := BoxMesh.new()
		c_reactor.size = Vector3(0.94, 0.50, 0.44)
		_add_mesh(head_t4, c_reactor, mat_armor_blue, Vector3(0.0, 0.24, -1.04))
		var c_coil := CylinderMesh.new()
		c_coil.top_radius = 0.09
		c_coil.bottom_radius = 0.09
		c_coil.height = 0.88
		c_coil.radial_segments = 14
		_add_mesh(head_t4, c_coil, mat_tier_glow, Vector3(0.0, 0.28, -1.06), Vector3(0.0, 0.0, 90.0))

		radar_dish = Node3D.new()
		radar_dish.name = "TurretRadarT4"
		radar_dish.position = Vector3(0.32, 0.58, -0.45)
		head_t4.add_child(radar_dish)
		var c_mast := CylinderMesh.new()
		c_mast.top_radius = 0.050
		c_mast.bottom_radius = 0.065
		c_mast.height = 0.34
		_add_mesh(radar_dish, c_mast, mat_chrome, Vector3(0.0, 0.14, 0.0))
		var c_dish := BoxMesh.new()
		c_dish.size = Vector3(0.54, 0.18, 0.11)
		_add_mesh(radar_dish, c_dish, mat_armor_olive, Vector3(0.0, 0.34, 0.0), Vector3(-16.0, 0.0, 0.0))
		var c_dish_bar := BoxMesh.new()
		c_dish_bar.size = Vector3(0.46, 0.045, 0.13)
		_add_mesh(radar_dish, c_dish_bar, mat_tier_glow, Vector3(0.0, 0.36, 0.04))

		# --- CANNON_TURRET TIER 5: Tri-Canhão Rail-Howitzer + Telêmetros laterais ---
		_add_mesh(barrel_t5, main_barrel, mat_barrel_steel, Vector3(0.0, 0.28, 1.34), Vector3(90.0, 0.0, 0.0))
		_add_mesh(barrel_t5, collar_b, mat_titanium_trim, Vector3(0.0, 0.28, 0.88), Vector3(90.0, 0.0, 0.0))
		_add_mesh(barrel_t5, brake, tip_material, Vector3(0.0, 0.28, 2.04))
		var range_pod := BoxMesh.new()
		range_pod.size = Vector3(0.28, 0.20, 0.62)
		for sx: float in [-0.56, 0.56]:
			_add_mesh(head_t5, range_pod, mat_gunmetal, Vector3(sx, 0.54, -0.10))
			_add_mesh(head_t5, c_dish_bar, mat_tier_glow, Vector3(sx, 0.54, 0.22))
		var spine_trim := BoxMesh.new()
		spine_trim.size = Vector3(0.68, 0.10, 0.72)
		_add_mesh(head_t5, spine_trim, mat_titanium_trim, Vector3(0.0, 0.50, -0.26))

	elif sid == &"freeze_turret":
		muzzle_z = 1.05
		var mat_cryo_core: StandardMaterial3D = _make_emissive(Color(0.24, 0.90, 1.0), 1.75)
		var mat_cryo_tier: StandardMaterial3D = _make_emissive(Color(0.44, 0.95, 1.0), 1.85, 0.84)
		var mat_titanium: StandardMaterial3D = _make_metal(Color(0.44, 0.48, 0.54), 0.90, 0.24)
		var mat_cryo_glass: StandardMaterial3D = _make_glass(Color(0.62, 0.95, 1.0), 0.26)
		tier_mats = [mat_tier_glow, mat_cryo_tier]

		# Câmara criogênica cilíndrica blindada + núcleo líquido ciano nítido
		var cryo_core := CylinderMesh.new()
		cryo_core.top_radius = 0.26
		cryo_core.bottom_radius = 0.30
		cryo_core.height = 0.86
		cryo_core.radial_segments = 18
		_add_mesh(head_pbr, cryo_core, mat_cryo_core, Vector3(0.0, 0.14, 0.0))

		var cryo_tank := CylinderMesh.new()
		cryo_tank.top_radius = 0.44
		cryo_tank.bottom_radius = 0.46
		cryo_tank.height = 0.92
		cryo_tank.radial_segments = 20
		_add_mesh(head_pbr, cryo_tank, mat_cryo_glass, Vector3(0.0, 0.14, 0.0))

		var cap_ring := CylinderMesh.new()
		cap_ring.top_radius = 0.52
		cap_ring.bottom_radius = 0.58
		cap_ring.height = 0.20
		cap_ring.radial_segments = 16
		_add_mesh(head_pbr, cap_ring, mat_gunmetal, Vector3(0.0, -0.26, 0.0))
		_add_mesh(head_pbr, cap_ring, mat_armor_blue, Vector3(0.0, 0.62, 0.0))

		# 3 aletas emissoras radiais de titânio/aço com pontas criogênicas ciano
		var fin_arm := BoxMesh.new()
		fin_arm.size = Vector3(0.13, 0.82, 0.32)
		var fin_tip := BoxMesh.new()
		fin_tip.size = Vector3(0.08, 0.24, 0.14)
		for i: int in range(3):
			var ang: float = TAU * float(i) / 3.0
			var dir := Vector3(sin(ang), 0.0, cos(ang))
			_add_mesh(head_pbr, fin_arm, mat_titanium, dir * 0.58 + Vector3(0.0, 0.18, 0.0), Vector3(-12.0, rad_to_deg(ang), 0.0))
			_add_mesh(head_pbr, fin_tip, optic_mat, dir * 0.68 + Vector3(0.0, 0.48, 0.0), Vector3(-12.0, rad_to_deg(ang), 0.0))

		# --- FREEZE_TURRET TIER 2: Gaiola protetora de aço + anel condensador ---
		var cryo_cage := CylinderMesh.new()
		cryo_cage.top_radius = 0.58
		cryo_cage.bottom_radius = 0.64
		cryo_cage.height = 0.14
		cryo_cage.radial_segments = 12
		_add_mesh(head_t2, cryo_cage, mat_armor_blue, Vector3(0.0, 0.74, 0.0))
		var bar_cage := BoxMesh.new()
		bar_cage.size = Vector3(0.09, 0.96, 0.13)
		for i: int in range(3):
			var ang: float = TAU * float(i) / 3.0 + PI / 3.0
			var dir := Vector3(sin(ang), 0.0, cos(ang))
			_add_mesh(head_t2, bar_cage, mat_gunmetal, dir * 0.54 + Vector3(0.0, 0.22, 0.0), Vector3(0.0, rad_to_deg(ang), 0.0))

		# --- FREEZE_TURRET TIER 3: +3 aletas extras (estrela de 6 aletas) ---
		for i: int in range(3):
			var ang: float = TAU * float(i) / 3.0 + PI / 3.0
			var dir := Vector3(sin(ang), 0.0, cos(ang))
			_add_mesh(head_t3, fin_arm, mat_titanium, dir * 0.64 + Vector3(0.0, 0.22, 0.0), Vector3(-16.0, rad_to_deg(ang), 0.0))
			_add_mesh(head_t3, fin_tip, mat_cryo_tier, dir * 0.76 + Vector3(0.0, 0.54, 0.0), Vector3(-16.0, rad_to_deg(ang), 0.0))

		# --- FREEZE_TURRET TIER 4: Bobina toroidal metálica + turbina criogênica ---
		var coil_t4 := TorusMesh.new()
		coil_t4.inner_radius = 0.48
		coil_t4.outer_radius = 0.58
		_add_mesh(head_t4, coil_t4, mat_chrome, Vector3(0.0, 0.84, 0.0))
		radar_dish = Node3D.new()
		radar_dish.name = "CryoRadarT4"
		radar_dish.position = Vector3(0.0, 0.98, 0.0)
		head_t4.add_child(radar_dish)
		var c_vane := BoxMesh.new()
		c_vane.size = Vector3(0.70, 0.11, 0.10)
		_add_mesh(radar_dish, c_vane, mat_chrome, Vector3.ZERO)

		# --- FREEZE_TURRET TIER 5: Obelisco Criogênico translúcido + Tripé de Aço + 2ª Órbita ---
		var tripod := BoxMesh.new()
		tripod.size = Vector3(0.10, 0.54, 0.16)
		for i: int in range(3):
			var ang: float = TAU * float(i) / 3.0
			var dir := Vector3(sin(ang), 0.0, cos(ang))
			_add_mesh(head_t5, tripod, mat_gunmetal, dir * 0.34 + Vector3(0.0, 1.08, 0.0), Vector3(-22.0, rad_to_deg(ang), 0.0))
		var obelisk := PrismMesh.new()
		obelisk.size = Vector3(0.36, 0.84, 0.36)
		_add_mesh(head_t5, obelisk, mat_cryo_tier, Vector3(0.0, 1.38, 0.0))
		tier5_orbit = Node3D.new()
		tier5_orbit.name = "Tier5CrystalOrbit"
		tier5_orbit.position = Vector3(0.0, 0.92, 0.0)
		head_t5.add_child(tier5_orbit)
		var orb_shard := PrismMesh.new()
		orb_shard.size = Vector3(0.14, 0.40, 0.14)
		for i: int in range(6):
			var ang: float = TAU * float(i) / 6.0
			_add_mesh(tier5_orbit, orb_shard, mat_cryo_tier, Vector3(cos(ang) * 0.88, 0.0, sin(ang) * 0.88), Vector3(18.0, rad_to_deg(ang), 14.0))

	if not inbox_path.is_empty():
		var imported := AssetSwapHelper.attach_fitted_model(barrel_group, inbox_path, Vector3(1.85, 1.45, 2.20), true, 0.0, -0.35, false, true)
		if imported != null:
			for mount: Node3D in [head_pbr, barrel_group]:
				for part: Node in mount.get_children():
					if part is MeshInstance3D and part.material_override != optic_mat and part.material_override != tip_material:
						part.hide()

	var tier_nodes: Dictionary = {
		2: [pedestal_t2, head_t2] as Array[Node3D],
		3: [head_t3, barrel_t3] as Array[Node3D],
		4: [head_t4] as Array[Node3D],
		5: [head_t5, barrel_t5] as Array[Node3D],
	}

	return {
		"sid": sid,
		"barrel_group": barrel_group,
		"optic_mat": optic_mat,
		"muzzle_z": muzzle_z,
		"tip_material": tip_material,
		"tier_nodes": tier_nodes,
		"radar_dish": radar_dish,
		"tier5_orbit": tier5_orbit,
		"tier_mats": tier_mats,
	}


static func apply_turret_tier_visuals(rig_data: Dictionary, head_node: Node3D, level: int) -> void:
	if rig_data.is_empty():
		return
	var tier_nodes: Variant = rig_data.get("tier_nodes", {})
	if tier_nodes is Dictionary:
		for tier_key: Variant in (tier_nodes as Dictionary).keys():
			var req_lvl: int = int(tier_key)
			var arr: Variant = (tier_nodes as Dictionary)[tier_key]
			if arr is Array:
				for n: Variant in arr:
					if n is Node3D and is_instance_valid(n):
						(n as Node3D).visible = (level >= req_lvl)

	if head_node != null:
		var scale_f: float = 1.0 + 0.05 * float(clampi(level - 1, 0, 4))
		head_node.scale = Vector3(scale_f, scale_f, scale_f)

	var sid: StringName = rig_data.get("sid", &"auto_turret") as StringName
	var acc: Dictionary = get_tier_accent_color(sid, level)
	var tier_col: Color = acc["color"] as Color
	var tier_energy: float = float(acc["energy"])

	var t_mats: Variant = rig_data.get("tier_mats", [])
	if t_mats is Array:
		for m: Variant in t_mats:
			if m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				var keep_alpha: float = sm.albedo_color.a
				sm.albedo_color = Color(tier_col.r, tier_col.g, tier_col.b, keep_alpha)
				sm.emission = tier_col
				sm.emission_energy_multiplier = tier_energy


static func _inject_micro_normal(mat: StandardMaterial3D, nor_tex: Texture2D, rough_tex: Texture2D, normal_scale: float, uv_scale: float) -> void:
	if mat.normal_texture == null and nor_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = nor_tex
		mat.normal_scale = normal_scale
	if mat.roughness_texture == null and rough_tex != null:
		mat.roughness_texture = rough_tex
	if mat.albedo_texture == null:
		mat.uv1_triplanar = true
		mat.uv1_scale = Vector3(uv_scale, uv_scale, uv_scale)


static func polish_character_pbr(root: Node, _squad_color: Color) -> void:
	if root == null or _is_headless():
		return
	var nor_tex := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_nor_gl_1k.jpg") as Texture2D if ResourceLoader.exists("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_nor_gl_1k.jpg") else null
	var rough_tex := load("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_rough_1k.jpg") as Texture2D if ResourceLoader.exists("res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_rough_1k.jpg") else null

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var surf_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 1
			for s_idx: int in range(maxi(1, surf_count)):
				var base_mat: Material = mi.get_active_material(s_idx)
				if base_mat is StandardMaterial3D:
					var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					# Paleta militar tática escura e realista (sem brilho plástico)
					var desaturated := Color(
						dup.albedo_color.r * 0.65 + 0.10,
						dup.albedo_color.g * 0.65 + 0.11,
						dup.albedo_color.b * 0.65 + 0.12,
						dup.albedo_color.a
					)
					dup.albedo_color = desaturated.lerp(Color(0.24, 0.27, 0.25, dup.albedo_color.a), 0.35)
					dup.roughness = clampf(dup.roughness, 0.56, 0.80)
					dup.metallic = clampf(dup.metallic, 0.20, 0.45)
					_inject_micro_normal(dup, nor_tex, rough_tex, 0.42, 1.8)
					mi.set_surface_override_material(s_idx, dup)
		for child: Node in cur.get_children():
			stack.append(child)


static func polish_weapon_pbr(root: Node, accent_color: Color) -> void:
	if root == null or _is_headless():
		return
	var nor_tex := load("res://assets/textures/pbr/metal_plate_02/metal_plate_02_nor_gl_1k.jpg") as Texture2D if ResourceLoader.exists("res://assets/textures/pbr/metal_plate_02/metal_plate_02_nor_gl_1k.jpg") else null
	var rough_tex := load("res://assets/textures/pbr/metal_plate_02/metal_plate_02_rough_1k.jpg") as Texture2D if ResourceLoader.exists("res://assets/textures/pbr/metal_plate_02/metal_plate_02_rough_1k.jpg") else null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var surf_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 1
			for s_idx: int in range(maxi(1, surf_count)):
				var base_mat: Material = mi.get_active_material(s_idx)
				if base_mat is StandardMaterial3D:
					var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color.lerp(Color(0.20, 0.23, 0.27), 0.52)
					dup.metallic = 0.86
					dup.roughness = 0.26
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.28
					dup.clearcoat_roughness = 0.30
					_inject_micro_normal(dup, nor_tex, rough_tex, 0.52, 2.8)
					mi.set_surface_override_material(s_idx, dup)
		for child: Node in cur.get_children():
			stack.append(child)

	# Filete tático discreto para identificação rápida da arma em combate
	if root is Node3D:
		var strip := BoxMesh.new()
		strip.size = Vector3(0.06, 0.04, 0.22)
		var smat := _make_emissive(accent_color, 1.65)
		_add_mesh(root as Node3D, strip, smat, Vector3(0.0, 0.10, 0.08), Vector3.ZERO, "WeaponAccentStrip")


static func polish_enemy_pbr(root: Node, enemy_id: StringName, accent_color: Color, _emit_pow: float) -> void:
	if root == null or _is_headless():
		return
	var is_heavy_metal: bool = enemy_id in [&"enemy_brute", &"enemy_boss", &"enemy_shieldbearer", &"enemy_artillery"]
	var is_armored: bool = is_heavy_metal or enemy_id in [&"enemy_support", &"enemy_saboteur"]
	var nor_path: String = (
		"res://assets/textures/pbr/metal_plate_02/metal_plate_02_nor_gl_1k.jpg"
		if is_heavy_metal
		else (
			"res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_nor_gl_1k.jpg"
			if is_armored
			else "res://assets/textures/pbr/rock_06/rock_06_nor_gl_1k.jpg"
		)
	)
	var rough_path: String = (
		"res://assets/textures/pbr/metal_plate_02/metal_plate_02_rough_1k.jpg"
		if is_heavy_metal
		else (
			"res://assets/textures/pbr/blue_metal_plate/blue_metal_plate_rough_1k.jpg"
			if is_armored
			else "res://assets/textures/pbr/rock_06/rock_06_rough_1k.jpg"
		)
	)
	var nor_tex := load(nor_path) as Texture2D if ResourceLoader.exists(nor_path) else null
	var rough_tex := load(rough_path) as Texture2D if ResourceLoader.exists(rough_path) else null

	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var surf_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 1
			for s_idx: int in range(maxi(1, surf_count)):
				var base_mat: Material = mi.get_active_material(s_idx)
				if base_mat is StandardMaterial3D:
					var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					# Quitina obsidiana / aço de blindagem de alto contraste por classe (SP16.1)
					var base_tone := Color(0.085, 0.095, 0.112, dup.albedo_color.a) if is_armored else Color(0.052, 0.058, 0.072, dup.albedo_color.a)
					var accent_weight: float = 0.14 if is_heavy_metal else 0.09
					dup.albedo_color = dup.albedo_color.lerp(base_tone, 0.80).lerp(accent_color, accent_weight)
					dup.metallic = 0.74 if is_heavy_metal else (0.58 if is_armored else 0.32)
					dup.roughness = 0.28 if is_armored else 0.25
					dup.clearcoat_enabled = true
					dup.clearcoat = 0.82 if not is_armored else 0.45
					dup.clearcoat_roughness = 0.16 if not is_armored else 0.28
					dup.emission_enabled = false
					_inject_micro_normal(dup, nor_tex, rough_tex, 0.82, 2.0)
					mi.set_surface_override_material(s_idx, dup)
		for child: Node in cur.get_children():
			stack.append(child)


static func tint_tactical_vanguard_pbr(root: Node) -> void:
	if root == null or _is_headless():
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.name.to_lower().contains("visor"):
				continue
			var surf_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 1
			for s_idx: int in range(maxi(1, surf_count)):
				var base_mat: Material = mi.get_active_material(s_idx)
				if base_mat is StandardMaterial3D:
					var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					# Modula a textura PBR original do Vanguard para verde-oliva/grafite tático do mockup
					dup.albedo_color = Color(0.42, 0.46, 0.39, dup.albedo_color.a)
					dup.roughness = clampf(dup.roughness, 0.45, 0.72)
					mi.set_surface_override_material(s_idx, dup)
		for child: Node in cur.get_children():
			stack.append(child)


static func tint_fortified_barrier_pbr(root: Node) -> void:
	if root == null or _is_headless():
		return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var surf_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 1
			for s_idx: int in range(maxi(1, surf_count)):
				var base_mat: Material = mi.get_active_material(s_idx)
				if base_mat is StandardMaterial3D:
					var dup := (base_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.albedo_color = Color(0.28, 0.31, 0.34, dup.albedo_color.a)
					dup.roughness = 0.86
					mi.set_surface_override_material(s_idx, dup)
		for child: Node in cur.get_children():
			stack.append(child)
