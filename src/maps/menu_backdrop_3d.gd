class_name MenuBackdrop3D
extends Node3D
## Cenário 3D vivo exibido ao fundo do Menu Principal (Etapa 22 — Fase M6).
## Fortaleza em platô sobre abismo vulcânico com rios de magma, Vanguard PBR,
## torretas refinadas MK.V, aranhas obsidiana e penhascos 360° Poly Haven.

const USES_VOLCANIC_FORTRESS_DIORAMA: bool = true

@onready var cam_pivot: Node3D = $CameraPivot
@onready var cam: Camera3D = $CameraPivot/Camera3D
@onready var actor_anchor: Node3D = $ActorAnchor
@onready var prop_anchor: Node3D = $PropAnchor

var _orbit_time: float = 0.0
var _showcase_turrets: Array[DefenseStructure] = []


func _ready() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if cam != null:
		cam.current = true
	_disable_showcase_sync(get_node_or_null("CoreShowcase"))
	_build_showcase_props()


func _process(delta: float) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	_orbit_time += delta
	if cam_pivot != null:
		cam_pivot.rotation.y = sin(_orbit_time * 0.14) * 0.28 + 0.08
	for idx: int in range(_showcase_turrets.size()):
		var t: DefenseStructure = _showcase_turrets[idx]
		if t != null and is_instance_valid(t):
			t.turret_yaw = 0.45 + sin(_orbit_time * 0.65 + float(idx) * 1.4) * 0.35


func _disable_showcase_sync(prop: Node) -> void:
	if prop == null:
		return
	var sync := prop.get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.public_visibility = false


func _build_showcase_props() -> void:
	var floor_mesh := get_node_or_null("FloorMesh") as MeshInstance3D
	if floor_mesh != null:
		floor_mesh.visible = false

	_build_volcanic_fortress_diorama()

	# 1. Soldado tático realista (Mixamo Vanguard ou fallback) em pronto-emprego
	if actor_anchor != null:
		var inbox_soldier: String = InboxAssetLoader.find_model_override(&"soldier", ["soldier", "vanguard", "swat", "exo"], true)
		var sol_path: String = inbox_soldier if not inbox_soldier.is_empty() else "res://assets/models/characters/soldier_frontline.glb"
		var sol_yaw: float = PI if (not inbox_soldier.is_empty() and sol_path.get_file().to_lower().begins_with("soldier")) else 0.0
		var sol := AssetSwapHelper.attach_fitted_model(
			actor_anchor,
			sol_path,
			Vector3(1.65, 2.25, 1.65),
			true,
			sol_yaw + 0.48,
			0.0,
			false,
			true
		)
		if sol != null:
			var sw := sol.find_child("Sword", true, false)
			if sw is Node3D:
				(sw as Node3D).visible = false
			if not inbox_soldier.is_empty():
				IndustrialRigBuilder.tint_tactical_vanguard_pbr(sol)
			else:
				IndustrialRigBuilder.polish_character_pbr(sol, Color(0.20, 0.76, 1.0))
			var ap := AssetSwapHelper.find_animation_player(sol)
			AssetSwapHelper.play_best_animation(ap, ["Idle_Gun_Pointing", "Idle", "Idle_Neutral"], true)

			var rifle_anchor := Node3D.new()
			rifle_anchor.position = Vector3(-0.24, 1.32, 0.38)
			rifle_anchor.rotation.y = 0.48
			actor_anchor.add_child(rifle_anchor)
			var w_holder := AssetSwapHelper.attach_fitted_model(
				rifle_anchor,
				"res://assets/models/weapons/weapon_assault.glb",
				Vector3(1.04, 0.34, 0.26),
				true,
				-PI * 0.5,
				-0.04,
				true
			)
			if w_holder != null:
				IndustrialRigBuilder.polish_weapon_pbr(w_holder, Color(1.0, 0.72, 0.24))

	if prop_anchor == null:
		return

	# 2. Três Torretas Refinadas M4 (MK.V) flanqueando o CORE no platô da fortaleza
	_showcase_turrets.clear()
	var turret_specs: Array[Dictionary] = [
		{"scene": "res://src/systems/turrets/cannon_turret.tscn", "pos": Vector3(-1.2, 0.0, 2.4), "lvl": 5, "yaw": 0.72},
		{"scene": "res://src/systems/turrets/auto_turret.tscn", "pos": Vector3(8.6, 0.0, -4.6), "lvl": 5, "yaw": 0.45},
		{"scene": "res://src/systems/turrets/freeze_turret.tscn", "pos": Vector3(8.2, 0.0, 1.8), "lvl": 5, "yaw": 0.35},
	]
	for idx: int in range(turret_specs.size()):
		var sp: Dictionary = turret_specs[idx]
		var ps := load(str(sp["scene"])) as PackedScene
		if ps == null:
			continue
		var t := ps.instantiate() as DefenseStructure
		if t == null:
			continue
		t.name = "MenuTurret_%d" % idx
		t.position = sp["pos"] as Vector3
		_disable_showcase_sync(t)
		prop_anchor.add_child(t)
		t.set_physics_process(false)
		t.upgrade_level = int(sp["lvl"])
		t.turret_yaw = float(sp["yaw"])
		t._update_visuals(0.02)
		if t._status_lbl != null:
			t._status_lbl.visible = false
		if t._hp_bar != null:
			t._hp_bar.visible = false
		_showcase_turrets.append(t)

	# 3. Duas Aranhas Obsidiana PBR nos rochedos externos à direita
	for sp_pos: Vector3 in [Vector3(13.8, -0.35, -6.2), Vector3(15.6, -0.55, -2.8)]:
		var sp_anchor := Node3D.new()
		sp_anchor.position = sp_pos
		prop_anchor.add_child(sp_anchor)
		var sp_holder := AssetSwapHelper.attach_fitted_model(
			sp_anchor,
			"res://assets/models/enemies/enemy_runner.glb",
			Vector3(2.35, 1.25, 2.35),
			true,
			-1.95,
			0.0,
			true,
			true
		)
		if sp_holder != null:
			IndustrialRigBuilder.polish_enemy_pbr(sp_holder, &"enemy_runner", Color(0.28, 0.30, 0.34), 0.0)
			var sap := AssetSwapHelper.find_animation_player(sp_holder)
			AssetSwapHelper.play_best_animation(sap, ["Idle", "Spider_Idle"], true)


func _build_volcanic_fortress_diorama() -> void:
	if prop_anchor == null:
		return

	var plateau := Node3D.new()
	plateau.name = "FortressMenuPlateau"
	plateau.position = Vector3(4.0, 0.0, -2.0)
	prop_anchor.add_child(plateau)

	var mat_deck := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/brushed_concrete_03",
		"brushed_concrete_03",
		Color(0.25, 0.27, 0.30),
		0.14,
		0.84,
		Vector3(0.45, 0.45, 0.45)
	)
	var mat_steel := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.16, 0.19, 0.23),
		0.78,
		0.40,
		Vector3(1.4, 1.4, 1.4)
	)
	var mat_cliff := AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/cliff_side",
		"cliff_side",
		Color(0.22, 0.19, 0.18),
		0.05,
		0.92,
		Vector3(0.25, 0.25, 0.25)
	)
	var mat_abyss := StandardMaterial3D.new()
	mat_abyss.albedo_color = Color(0.06, 0.05, 0.05)
	mat_abyss.roughness = 0.96

	var mat_magma := StandardMaterial3D.new()
	mat_magma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_magma.albedo_color = Color(1.75, 0.58, 0.10)

	# Laje octogonal de concreto escuro + moldura chanfrada em aço + muralha até o abismo
	var deck := MeshInstance3D.new()
	var dcyl := CylinderMesh.new()
	dcyl.top_radius = 11.4
	dcyl.bottom_radius = 11.8
	dcyl.height = 0.60
	dcyl.radial_segments = 8
	deck.mesh = dcyl
	deck.position = Vector3(0.0, -0.32, 0.0)
	deck.rotation.y = PI / 8.0
	deck.material_override = mat_deck
	plateau.add_child(deck)

	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = 12.1
	rcyl.bottom_radius = 12.4
	rcyl.height = 0.72
	rcyl.radial_segments = 8
	rim.mesh = rcyl
	rim.position = Vector3(0.0, -0.44, 0.0)
	rim.rotation.y = PI / 8.0
	rim.material_override = mat_steel
	plateau.add_child(rim)

	var cliff_core := MeshInstance3D.new()
	var ccyl := CylinderMesh.new()
	ccyl.top_radius = 11.4
	ccyl.bottom_radius = 14.5
	ccyl.height = 11.2
	ccyl.radial_segments = 8
	cliff_core.mesh = ccyl
	cliff_core.position = Vector3(0.0, -6.2, 0.0)
	cliff_core.rotation.y = PI / 8.0
	cliff_core.material_override = mat_cliff
	plateau.add_child(cliff_core)

	# Guarda-corpos duplos industriais nas bordas do platô
	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(8.6, 0.08, 0.10)
	var post_box := BoxMesh.new()
	post_box.size = Vector3(0.12, 0.92, 0.12)
	for edge_i: int in range(8):
		if edge_i == 2 or edge_i == 6:
			continue # Passagens abertas das pontes
		var ang: float = TAU * float(edge_i) / 8.0
		var dir := Vector3(sin(ang), 0.0, cos(ang))
		for h_rail: float in [0.46, 0.86]:
			var rm := MeshInstance3D.new()
			rm.mesh = rail_box
			rm.position = dir * 11.2 + Vector3(0.0, h_rail, 0.0)
			rm.rotation.y = ang
			rm.material_override = mat_steel
			plateau.add_child(rm)
		for p_off: float in [-3.4, 0.0, 3.4]:
			var pm := MeshInstance3D.new()
			pm.mesh = post_box
			pm.position = dir * 11.2 + Vector3(cos(ang) * p_off, 0.44, -sin(ang) * p_off)
			pm.material_override = mat_steel
			plateau.add_child(pm)

	# Pontes gradeadas laterais
	var br_box := BoxMesh.new()
	br_box.size = Vector3(14.0, 0.45, 4.4)
	for bx: float in [-17.0, 17.0]:
		var br := MeshInstance3D.new()
		br.mesh = br_box
		br.position = Vector3(bx, -0.25, 0.0)
		br.material_override = mat_steel
		plateau.add_child(br)

	# Fundo do abismo vulcânico + 4 rios de magma brilhando (zero OmniLight3D)
	var abyss := MeshInstance3D.new()
	var aplane := PlaneMesh.new()
	aplane.size = Vector2(220.0, 220.0)
	abyss.mesh = aplane
	abyss.position = Vector3(0.0, -11.5, 0.0)
	abyss.material_override = mat_abyss
	plateau.add_child(abyss)

	var river_mesh := BoxMesh.new()
	river_mesh.size = Vector3(44.0, 0.16, 2.8)
	for r_spec: Array in [
		[Vector3(14.0, -7.2, -13.0), -0.48],
		[Vector3(21.0, -7.4, 2.0), 0.62],
		[Vector3(-8.0, -7.6, -21.0), 0.28],
		[Vector3(9.0, -7.0, 14.0), -0.75],
	]:
		var riv := MeshInstance3D.new()
		riv.mesh = river_mesh
		riv.position = r_spec[0] as Vector3
		riv.rotation.y = float(r_spec[1])
		riv.material_override = mat_magma
		plateau.add_child(riv)

	# Penhascos 360° Poly Haven reais cercando o platô e o abismo (zero BoxMesh de montanha)
	var cliff_models: Array[String] = [
		"res://assets/models/nature/namaqualand_boulder_03/namaqualand_boulder_03_1k.gltf",
		"res://assets/models/nature/namaqualand_boulder_04/namaqualand_boulder_04_1k.gltf",
		"res://assets/models/nature/rock_07/rock_07_1k.gltf",
		"res://assets/models/nature/rock_moss_set_01/rock_moss_set_01_1k.gltf",
	]
	for i: int in range(14):
		var ang: float = TAU * float(i) / 14.0
		var dist: float = 21.0 + fmod(float(i) * 5.7, 14.0)
		var pos := Vector3(cos(ang) * dist, -9.2, sin(ang) * dist)
		var rk := Node3D.new()
		rk.position = pos
		plateau.add_child(rk)
		var h_cliff: float = 11.0 + fmod(float(i) * 3.1, 7.5)
		AssetSwapHelper.attach_fitted_model(rk, cliff_models[i % cliff_models.size()], Vector3(h_cliff * 1.1, h_cliff, h_cliff * 1.1), true, ang + 0.6, 0.0, true, true)
