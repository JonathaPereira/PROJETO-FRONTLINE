class_name PlayerSoldier
extends CharacterBody3D
## Controlador do soldado em campo (1 a 4 jogadores) com visual composto estilizado,
## animação procedural de corrida/recuo, muzzle flash e câmera individual com shake leve.

enum LifeState {
	ALIVE,
	DOWNED,
	DEAD_WAITING_ROUND,
}

const PLAYER_COLORS: Array[Color] = [
	Color(0.20, 0.76, 1.00), # Azul Ciano
	Color(0.25, 0.90, 0.45), # Verde Tático
	Color(1.00, 0.75, 0.20), # Âmbar
	Color(0.92, 0.38, 0.95), # Magenta
]

const MOVE_SPEED: float = 6.4
const MOVE_ACCEL: float = 34.0
const MOVE_DECEL: float = 38.0
const DASH_SPEED: float = 15.5
const DASH_DURATION: float = 0.26
const DASH_COOLDOWN: float = 2.4
const MASK_AIM_LOS: int = 1 | 2
const AIM_ASSIST_MAX_RANGE: float = 28.0
const AIM_ASSIST_CONE_RAD: float = 0.261799 # 15 graus
const DOWNED_DURATION: float = 12.0
const REVIVE_DURATION: float = 2.2
const REVIVE_RADIUS: float = 3.2
const REPAIR_RADIUS: float = 4.6
const REPAIR_RATE: float = 28.0
const DEFAULT_CAMERA_YAW_DEG: float = -38.0
const CAMERA_KEY_ROTATE_SPEED: float = 2.05
const CAMERA_MOUSE_DRAG_SENS: float = 0.0068

@export var weapon_arsenal: Array[WeaponData] = [
	preload("res://src/data/resources/weapons/assault_rifle.tres"),
	preload("res://src/data/resources/weapons/plasma_rifle.tres"),
	preload("res://src/data/resources/weapons/grenade_launcher.tres"),
	preload("res://src/data/resources/weapons/sniper_rifle.tres"),
]
@export var equip_slot_1_data: EquipmentData = preload("res://src/data/resources/equipment/frag_grenade.tres")
@export var equip_slot_2_data: EquipmentData = preload("res://src/data/resources/equipment/portable_mine.tres")

var peer_id: int = 1
var color_index: int = 0
var display_name: String = "Soldado"

var max_health: float = 100.0
var health: float = 100.0
var life_state: int = LifeState.ALIVE
var downed_timer: float = 0.0

var aim_yaw: float = 0.0
var active_weapon_index: int = 0
var ammo_in_mag: int = 30
var max_ammo: int = 30
var is_reloading: bool = false
var dash_cooldown_left: float = 0.0
var equip_1_cooldown_left: float = 0.0
var equip_2_cooldown_left: float = 0.0
var interaction_progress: float = 0.0
var is_build_mode_active: bool = false
var mounted_turret_uid: int = 0
var is_dashing: bool = false

var _weapon_mags: Array[int] = []
var _fire_cooldown: float = 0.0
var _reload_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.FORWARD
var _dash_afterimage_timer: float = 0.0
var _visual_lean_x: float = 0.0
var _visual_lean_z: float = 0.0
var _prev_dash_pressed: bool = false
var _prev_reload_pressed: bool = false
var _prev_equip_1_pressed: bool = false
var _prev_equip_2_pressed: bool = false
var _repair_accumulator: float = 0.0
var _revive_progress: float = 0.0
var _last_emitted_state: int = -1
var _last_emitted_timer: float = -1.0
var _gamepad_aim_dir: Vector3 = Vector3.FORWARD
var is_aim_assist_active: bool = false
var assisted_target_world_pos: Vector3 = Vector3.FORWARD
var camera_zoom_level: float = 1.0
var _target_zoom_level: float = 1.0
var camera_yaw_rad: float = deg_to_rad(DEFAULT_CAMERA_YAW_DEG)
var _target_camera_yaw: float = deg_to_rad(DEFAULT_CAMERA_YAW_DEG)
var _is_mouse_orbiting: bool = false
var _orbit_mouse_button: int = 0
var _muzzle_star_rig: Node3D = null

# Estado visual e animação
var _walk_cycle: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _recoil_offset: float = 0.0
var _camera_trauma: float = 0.0
var _prev_visual_pos: Vector3 = Vector3.ZERO
var _last_visual_weapon_idx: int = -1
var _camera_base_local_pos: Vector3 = Vector3(0.0, 14.5, 16.2)
var _soldier_anim_player: AnimationPlayer = null
var _soldier_anim_tree: AnimationTree = null
var _locomotion_blend_2d: Vector2 = Vector2.ZERO
var _weapon_switch_kick: float = 0.0
var _smoothed_move_vel: Vector2 = Vector2.ZERO
var _disp_accum: Vector2 = Vector2.ZERO
var _disp_time: float = 0.0
var _last_disp_vel: Vector2 = Vector2.ZERO
var _is_locomoting: bool = false
var _has_external_soldier: bool = false
var _weapon_attached_to_bone: bool = false
var _weapon_base_pos: Vector3 = Vector3(0.36, 1.0, 0.34)
var _weapon_base_rot: Vector3 = Vector3.ZERO
var _reload_anim_dip: float = 0.0
var _idle_breath_t: float = 0.0
var active_hazard: StringName = &""
var _hazard_clear_timer: float = 0.0
var _hazard_move_mult: float = 1.0
var _lava_text_cooldown: float = 0.0
var _lava_fire_particles: CPUParticles3D = null
var _hazard_ring_mesh: MeshInstance3D = null

@onready var input_state: PlayerInputState = $InputState
@onready var server_sync: MultiplayerSynchronizer = $ServerSync
@onready var ground_ring: MeshInstance3D = $GroundRing
@onready var visual_rig: Node3D = $VisualRig
@onready var leg_left: MeshInstance3D = $VisualRig/LegLeft
@onready var leg_right: MeshInstance3D = $VisualRig/LegRight
@onready var body_mesh: MeshInstance3D = $VisualRig/BodyMesh
@onready var weapon_rig: Node3D = $VisualRig/WeaponRig
@onready var model_assault: Node3D = $VisualRig/WeaponRig/ModelAssault
@onready var model_plasma: Node3D = $VisualRig/WeaponRig/ModelPlasma
@onready var model_grenade: Node3D = $VisualRig/WeaponRig/ModelGrenade
@onready var model_sniper: Node3D = $VisualRig/WeaponRig/ModelSniper
@onready var muzzle_flash: MeshInstance3D = $VisualRig/WeaponRig/MuzzleFlash
@onready var muzzle_light: OmniLight3D = $VisualRig/WeaponRig/MuzzleLight
@onready var muzzle_point: Marker3D = $VisualRig/MuzzlePoint
@onready var camera_rig: Node3D = $PlayerCameraRig
@onready var camera_3d: Camera3D = $PlayerCameraRig/Camera3D
@onready var status_label: Label3D = $StatusLabel


func _enter_tree() -> void:
	peer_id = _parse_peer_id_from_name(name)
	set_multiplayer_authority(1)

	var in_state := get_node_or_null("InputState") as PlayerInputState
	if in_state != null:
		in_state.configure_authority(peer_id)

	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.set_multiplayer_authority(1)
		var config := SceneReplicationConfig.new()
		for prop: NodePath in [
			^".:global_position",
			^".:aim_yaw",
			^".:downed_timer",
			^".:dash_cooldown_left",
			^".:equip_1_cooldown_left",
			^".:equip_2_cooldown_left",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		for prop: NodePath in [
			^".:health",
			^".:max_health",
			^".:life_state",
			^".:active_weapon_index",
			^".:ammo_in_mag",
			^".:max_ammo",
			^".:is_reloading",
			^".:color_index",
			^".:display_name",
			^".:interaction_progress",
			^".:mounted_turret_uid",
			^".:is_dashing",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = config


func _ready() -> void:
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.55
	floor_constant_speed = true
	floor_stop_on_slope = true
	wall_min_slide_angle = 0.0
	safe_margin = 0.015
	max_slides = 8
	_target_zoom_level = SaveManager.get_camera_zoom()
	camera_zoom_level = _target_zoom_level
	_weapon_mags.clear()
	for w: WeaponData in weapon_arsenal:
		_weapon_mags.append(w.magazine_size if w != null else 30)
	_sync_active_weapon_ammo()
	_prev_visual_pos = global_position

	if camera_3d != null:
		_camera_base_local_pos = camera_3d.position
		camera_3d.current = is_local_owner() and not DisplayServer.get_name().to_lower().contains("headless")
	camera_yaw_rad = camera_rig.rotation.y if camera_rig != null else deg_to_rad(DEFAULT_CAMERA_YAW_DEG)
	_target_camera_yaw = camera_yaw_rad

	_apply_player_color()
	_refresh_weapon_mesh()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_attach_soldier_and_weapons()
	_update_visuals(0.0)


func _attach_soldier_and_weapons() -> void:
	if visual_rig != null:
		var inbox_soldier: String = InboxAssetLoader.find_model_override(
			&"soldier",
			["soldier", "vanguard", "swat", "exo", "character", "t-pose"],
			true
		)
		var using_inbox_soldier: bool = not inbox_soldier.is_empty()
		var soldier_path: String = inbox_soldier if using_inbox_soldier else "res://assets/models/characters/soldier_frontline.glb"
		var soldier_yaw: float = PI if (using_inbox_soldier and soldier_path.get_file().to_lower().begins_with("soldier")) else 0.0
		var soldier_holder := AssetSwapHelper.attach_fitted_model(
			visual_rig,
			soldier_path,
			Vector3(1.65, 2.25, 1.65),
			true,
			soldier_yaw,
			0.0,
			false,
			true
		)
		if soldier_holder != null:
			_has_external_soldier = true
			for part_name: String in [
				"LegLeft", "LegRight", "BodyMesh", "ChestPlate",
				"ShoulderLeft", "ShoulderRight", "ArmLeft", "ArmRight",
				"BackpackMesh", "HelmetMesh", "VisorMesh",
			]:
				var part := visual_rig.get_node_or_null(part_name) as Node3D
				if part != null:
					part.visible = false
			var sword_node: Node = soldier_holder.find_child("Sword", true, false)
			if sword_node is Node3D:
				(sword_node as Node3D).visible = false
			_soldier_anim_player = AssetSwapHelper.find_animation_player(soldier_holder)
			if using_inbox_soldier and _soldier_anim_player != null:
				var clip_paths: Array[String] = InboxAssetLoader.list_animation_clips(&"soldier", soldier_path)
				InboxAssetLoader.merge_external_animations(_soldier_anim_player, clip_paths)
				_soldier_anim_tree = InboxAssetLoader.build_locomotion_blend_tree(soldier_holder, _soldier_anim_player)
				IndustrialRigBuilder.tint_tactical_vanguard_pbr(soldier_holder)
			else:
				IndustrialRigBuilder.polish_character_pbr(soldier_holder, get_player_color())
			if _soldier_anim_tree == null:
				AssetSwapHelper.play_best_animation(_soldier_anim_player, ["Idle_Gun_Pointing", "Idle_Neutral", "Idle"], true)

			# Acopla WeaponRig fisicamente no osso da arma/mao quando houver rig de arma dedicado;
			# para Mixamo sem animacao de rifle dedicada (_soldier_anim_tree == null), posiciona no pronto-emprego do ombro direito
			var skel: Skeleton3D = _find_skeleton_3d(soldier_holder)
			if skel != null and weapon_rig != null:
				var target_bone := ""
				if skel.find_bone("Weapon") >= 0:
					target_bone = "Weapon"
				elif skel.find_bone("Hand.R") >= 0:
					target_bone = "Hand.R"
				elif _soldier_anim_tree != null:
					for b_cand: String in ["mixamorig_RightHand", "mixamorig:RightHand", "RightHand"]:
						if skel.find_bone(b_cand) >= 0:
							target_bone = b_cand
							break
				if not target_bone.is_empty():
					var ba := BoneAttachment3D.new()
					ba.name = "WeaponBoneAttachment"
					ba.bone_name = target_bone
					skel.add_child(ba)
					# Calcula fator inverso de escala acumulada do Skeleton3D ate visual_rig
					var combined_scale: float = 1.0
					var cur_n: Node = skel
					while cur_n != null and cur_n != visual_rig:
						if cur_n is Node3D:
							combined_scale *= maxf(0.001, (cur_n as Node3D).scale.x)
						cur_n = cur_n.get_parent()
					var inv_s: float = 1.0 / maxf(0.001, combined_scale)
					weapon_rig.reparent(ba, false)
					weapon_rig.scale = Vector3(inv_s, inv_s, inv_s)
					weapon_rig.position = Vector3(0.0, 0.0, 0.05 * inv_s)
					weapon_rig.rotation = Vector3(-PI * 0.5, PI, 0.0) if target_bone == "Weapon" else Vector3(0.0, 0.0, 0.0)
					_weapon_base_pos = weapon_rig.position
					_weapon_base_rot = weapon_rig.rotation
					_weapon_attached_to_bone = true
					if muzzle_point != null:
						muzzle_point.reparent(weapon_rig, false)
						muzzle_point.position = Vector3(0.0, 0.04, 0.78)
						muzzle_point.scale = Vector3.ONE
				elif using_inbox_soldier:
					weapon_rig.position = Vector3(-0.30, 1.32, 0.42)
					weapon_rig.rotation = Vector3.ZERO
					weapon_rig.scale = Vector3(1.12, 1.12, 1.12)
					_weapon_base_pos = weapon_rig.position
					_weapon_base_rot = weapon_rig.rotation
					if muzzle_point != null:
						muzzle_point.position = Vector3(-0.30, 1.36, 1.22)

			var pcol: Color = get_player_color()
			if not using_inbox_soldier:
				# Detalhes táticos luminosos na armadura e mochila apenas no modelo base
				var accent_mat := StandardMaterial3D.new()
				accent_mat.albedo_color = pcol
				accent_mat.emission_enabled = true
				accent_mat.emission = pcol
				accent_mat.emission_energy_multiplier = 1.9

				var pack_core := MeshInstance3D.new()
				var pbox := BoxMesh.new()
				pbox.size = Vector3(0.24, 0.34, 0.10)
				pack_core.mesh = pbox
				pack_core.material_override = accent_mat
				var torso_bone: String = "Torso" if (skel != null and skel.find_bone("Torso") >= 0) else ("Chest" if (skel != null and skel.find_bone("Chest") >= 0) else "")
				if skel != null and not torso_bone.is_empty():
					var tba := BoneAttachment3D.new()
					tba.name = "TacticalAccentBone"
					tba.bone_name = torso_bone
					skel.add_child(tba)
					var inv_t: float = 1.0 / maxf(0.001, weapon_rig.scale.x if _weapon_attached_to_bone else 1.0)
					if _weapon_attached_to_bone:
						pack_core.scale = Vector3(inv_t, inv_t, inv_t)
						pack_core.position = Vector3(0.0, 0.08 * inv_t, -0.24 * inv_t)
					else:
						pack_core.position = Vector3(0.0, 1.48, -0.24)
					tba.add_child(pack_core)
				else:
					pack_core.position = Vector3(0.0, 1.48, -0.24)
					visual_rig.add_child(pack_core)

				for sx: float in [-0.42, 0.42]:
					var sh_strip := MeshInstance3D.new()
					var sbox := BoxMesh.new()
					sbox.size = Vector3(0.10, 0.06, 0.24)
					sh_strip.mesh = sbox
					sh_strip.position = Vector3(sx, 1.78, 0.0)
					sh_strip.material_override = accent_mat
					visual_rig.add_child(sh_strip)

			# Silhueta sutil para manter leitura atras de rochas/barreiras
			var occ_ring := MeshInstance3D.new()
			var occ_torus := TorusMesh.new()
			occ_torus.inner_radius = 0.68
			occ_torus.outer_radius = 0.78
			occ_ring.mesh = occ_torus
			occ_ring.position = Vector3(0.0, 0.06, 0.0)
			var occ_mat := StandardMaterial3D.new()
			occ_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			occ_mat.no_depth_test = true
			occ_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			occ_mat.albedo_color = Color(pcol.r, pcol.g, pcol.b, 0.30)
			occ_ring.material_override = occ_mat
			visual_rig.add_child(occ_ring)

		# Partículas de fogo nos pés ao pisar na lava
		_lava_fire_particles = CPUParticles3D.new()
		_lava_fire_particles.position = Vector3(0.0, 0.16, 0.0)
		_lava_fire_particles.amount = 18
		_lava_fire_particles.lifetime = 0.55
		_lava_fire_particles.emitting = false
		_lava_fire_particles.direction = Vector3(0.0, 1.0, 0.0)
		_lava_fire_particles.spread = 38.0
		_lava_fire_particles.initial_velocity_min = 1.6
		_lava_fire_particles.initial_velocity_max = 3.4
		var lmesh := SphereMesh.new()
		lmesh.radius = 0.11
		lmesh.height = 0.22
		var lmat := StandardMaterial3D.new()
		lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lmat.albedo_color = Color(1.0, 0.42, 0.08)
		lmesh.material = lmat
		_lava_fire_particles.mesh = lmesh
		add_child(_lava_fire_particles)

	var weapon_specs: Array[Dictionary] = [
		{"node": model_assault, "keys": ["weapon_assault", "assault"], "default": "res://assets/models/weapons/weapon_assault.glb", "dim": Vector3(1.04, 0.34, 0.26), "accent": Color(1.0, 0.72, 0.24)},
		{"node": model_plasma, "keys": ["weapon_plasma", "plasma"], "default": "res://assets/models/weapons/weapon_plasma.glb", "dim": Vector3(1.10, 0.36, 0.28), "accent": Color(0.22, 0.92, 1.0)},
		{"node": model_grenade, "keys": ["weapon_grenade", "grenade"], "default": "res://assets/models/weapons/weapon_grenade.glb", "dim": Vector3(1.12, 0.40, 0.30), "accent": Color(1.0, 0.44, 0.14)},
		{"node": model_sniper, "keys": ["weapon_sniper", "sniper"], "default": "res://assets/models/weapons/weapon_sniper.glb", "dim": Vector3(1.38, 0.34, 0.26), "accent": Color(0.95, 0.28, 0.34)},
	]
	for wspec: Dictionary in weapon_specs:
		var w_node := wspec["node"] as Node3D
		if w_node == null:
			continue
		var w_keys: Array[String] = []
		for k: Variant in wspec["keys"]:
			w_keys.append(str(k))
		var inbox_w: String = InboxAssetLoader.find_model_override(&"weapons", w_keys, false)
		var w_path: String = inbox_w if not inbox_w.is_empty() else str(wspec["default"])
		var w_holder := AssetSwapHelper.attach_fitted_model(w_node, w_path, wspec["dim"] as Vector3, true, -PI * 0.5, -0.04, true)
		if w_holder != null and inbox_w.is_empty():
			IndustrialRigBuilder.polish_weapon_pbr(w_holder, wspec["accent"] as Color)

	_upgrade_muzzle_flash_star()


func _upgrade_muzzle_flash_star() -> void:
	if muzzle_flash == null or _muzzle_star_rig != null:
		return
	muzzle_flash.mesh = null
	muzzle_flash.scale = Vector3.ONE
	muzzle_flash.position = Vector3(0.0, 0.04, 0.72)

	var star := Node3D.new()
	star.name = "MuzzleFlashStar"
	muzzle_flash.add_child(star)
	_muzzle_star_rig = star

	var mat_core := StandardMaterial3D.new()
	mat_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_core.albedo_color = Color(1.95, 1.58, 0.72, 1.0)

	var mat_flare := StandardMaterial3D.new()
	mat_flare.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_flare.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_flare.albedo_color = Color(1.65, 1.02, 0.24, 0.86)

	var core_cone := CylinderMesh.new()
	core_cone.top_radius = 0.012
	core_cone.bottom_radius = 0.095
	core_cone.height = 0.62
	var core_mi := MeshInstance3D.new()
	core_mi.mesh = core_cone
	core_mi.material_override = mat_core
	core_mi.rotation.x = PI * 0.5
	core_mi.position = Vector3(0.0, 0.0, 0.28)
	star.add_child(core_mi)

	var spike_mesh := BoxMesh.new()
	spike_mesh.size = Vector3(0.54, 0.055, 0.16)
	for i: int in range(3):
		var blade := MeshInstance3D.new()
		blade.mesh = spike_mesh
		blade.material_override = mat_flare
		blade.rotation.z = deg_to_rad(60.0 * float(i))
		blade.position = Vector3(0.0, 0.0, 0.05)
		star.add_child(blade)


func _find_skeleton_3d(root: Node) -> Skeleton3D:
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Skeleton3D:
			return cur as Skeleton3D
		for c: Node in cur.get_children():
			stack.append(c)
	return null


func setup_identity(p_peer_id: int, p_color_idx: int, p_name: String) -> void:
	peer_id = p_peer_id
	color_index = p_color_idx
	display_name = p_name
	_apply_player_color()


func is_local_owner() -> bool:
	return peer_id == NetworkManager.get_local_peer_id()


func get_player_color() -> Color:
	return PLAYER_COLORS[posmod(color_index, PLAYER_COLORS.size())]


func get_aim_world_position() -> Vector3:
	if input_state != null:
		return input_state.aim_world_pos
	return global_position + Vector3.FORWARD * 6.0


func get_active_weapon_data() -> WeaponData:
	if weapon_arsenal.is_empty():
		return null
	var idx: int = clampi(active_weapon_index, 0, weapon_arsenal.size() - 1)
	return weapon_arsenal[idx]


func add_camera_trauma(amount: float) -> void:
	_camera_trauma = clampf(_camera_trauma + amount, 0.0, 1.0)


func set_camera_zoom(val: float) -> void:
	_target_zoom_level = clampf(val, 0.55, 1.40)


func adjust_camera_zoom(delta_val: float) -> void:
	set_camera_zoom(_target_zoom_level + delta_val)
	SaveManager.set_setting("camera_zoom", _target_zoom_level, true)


func set_camera_yaw(yaw_rad: float) -> void:
	_target_camera_yaw = wrapf(yaw_rad, -PI, PI)


func adjust_camera_yaw(delta_rad: float) -> void:
	_target_camera_yaw = wrapf(_target_camera_yaw + delta_rad, -PI, PI)


func reset_camera_yaw() -> void:
	_target_camera_yaw = deg_to_rad(DEFAULT_CAMERA_YAW_DEG)


func get_camera_yaw() -> float:
	if camera_rig != null:
		return camera_rig.rotation.y
	return camera_yaw_rad


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_owner() or InputDeviceManager.ui_modal_open:
		return
	if input_state != null and input_state.is_using_simulated_input():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed:
				if mb.double_click:
					reset_camera_yaw()
				else:
					_is_mouse_orbiting = true
					_orbit_mouse_button = MOUSE_BUTTON_MIDDLE
			elif _orbit_mouse_button == MOUSE_BUTTON_MIDDLE:
				_is_mouse_orbiting = false
				_orbit_mouse_button = 0
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed and not is_build_mode_active:
				_is_mouse_orbiting = true
				_orbit_mouse_button = MOUSE_BUTTON_RIGHT
			elif not mb.pressed and _orbit_mouse_button == MOUSE_BUTTON_RIGHT:
				_is_mouse_orbiting = false
				_orbit_mouse_button = 0
	elif event is InputEventMouseMotion and _is_mouse_orbiting:
		if not Input.is_mouse_button_pressed(_orbit_mouse_button) or (is_build_mode_active and _orbit_mouse_button == MOUSE_BUTTON_RIGHT):
			_is_mouse_orbiting = false
			_orbit_mouse_button = 0
			return
		var mm := event as InputEventMouseMotion
		adjust_camera_yaw(-mm.relative.x * CAMERA_MOUSE_DRAG_SENS)


func _process(delta: float) -> void:
	if is_local_owner():
		_sample_local_input()
		_update_local_camera(delta)

	_update_visuals(delta)
	_emit_local_state_if_changed()


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_host():
		return

	if life_state == LifeState.DEAD_WAITING_ROUND:
		velocity = Vector3.ZERO
		return

	if life_state == LifeState.DOWNED:
		velocity = Vector3.ZERO
		downed_timer = maxf(0.0, downed_timer - delta)
		if downed_timer <= 0.0:
			life_state = LifeState.DEAD_WAITING_ROUND
			interaction_progress = 0.0
			_emit_local_state_if_changed()
		return

	_process_timers(delta)
	_process_movement_and_aim(delta)
	_process_weapon(delta)
	_process_equipments()
	_process_interaction(delta)


static func rotate_input_by_camera_yaw(screen_vec: Vector2, cam_yaw: float) -> Vector2:
	if absf(cam_yaw) < 0.0001 or screen_vec.length_squared() < 0.00001:
		return screen_vec
	var c: float = cos(cam_yaw)
	var s: float = sin(cam_yaw)
	return Vector2(screen_vec.x * c + screen_vec.y * s, -screen_vec.x * s + screen_vec.y * c)


func _sample_local_input() -> void:
	if input_state == null or input_state.is_using_simulated_input():
		return
	if InputDeviceManager.ui_modal_open:
		input_state.move_input = Vector2.ZERO
		input_state.is_firing = false
		input_state.reload_pressed = false
		input_state.dash_pressed = false
		input_state.interact_held = false
		input_state.equip_1_pressed = false
		input_state.equip_2_pressed = false
		is_aim_assist_active = false
		_is_mouse_orbiting = false
		_orbit_mouse_button = 0
		return

	var cam_yaw: float = camera_rig.rotation.y if camera_rig != null else 0.0
	var raw_move := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if InputDeviceManager.is_using_gamepad():
		var move_dz: float = SaveManager.get_gamepad_deadzone()
		var move_sens: float = SaveManager.get_gamepad_move_sensitivity()
		var mag: float = raw_move.length()
		if mag <= move_dz:
			input_state.move_input = Vector2.ZERO
		else:
			var scaled: float = clampf(((mag - move_dz) / maxf(0.05, 1.0 - move_dz)), 0.0, 1.0)
			var curved: float = pow(scaled, 1.25) * move_sens
			input_state.move_input = rotate_input_by_camera_yaw(raw_move.normalized() * clampf(curved, 0.0, 1.0), cam_yaw)
	else:
		input_state.move_input = rotate_input_by_camera_yaw(raw_move, cam_yaw)

	input_state.is_firing = Input.is_action_pressed("fire") and not is_build_mode_active
	input_state.reload_pressed = Input.is_action_pressed("reload")
	input_state.dash_pressed = Input.is_action_pressed("dash")
	input_state.interact_held = Input.is_action_pressed("interact")
	input_state.equip_1_pressed = Input.is_action_pressed("equip_slot_1")
	input_state.equip_2_pressed = Input.is_action_pressed("equip_slot_2")

	var cam_dt: float = get_process_delta_time()
	var pad_view_held: bool = InputDeviceManager.is_using_gamepad() and Input.is_action_pressed("scoreboard")
	if InputDeviceManager.is_using_gamepad():
		if pad_view_held:
			if Input.is_action_just_pressed("structure_slot_1"):
				adjust_camera_zoom(-0.12)
			elif Input.is_action_just_pressed("structure_slot_3"):
				adjust_camera_zoom(0.12)
			if Input.is_action_pressed("structure_slot_4"):
				adjust_camera_yaw(CAMERA_KEY_ROTATE_SPEED * cam_dt)
			elif Input.is_action_pressed("structure_slot_2"):
				adjust_camera_yaw(-CAMERA_KEY_ROTATE_SPEED * cam_dt)
			if Input.is_action_just_pressed("weapon_next"):
				reset_camera_yaw()
	else:
		if Input.is_action_just_pressed("camera_zoom_in"):
			adjust_camera_zoom(-0.10)
		elif Input.is_action_just_pressed("camera_zoom_out"):
			adjust_camera_zoom(0.10)
		if Input.is_action_pressed("camera_rotate_left"):
			adjust_camera_yaw(CAMERA_KEY_ROTATE_SPEED * cam_dt)
		elif Input.is_action_pressed("camera_rotate_right"):
			adjust_camera_yaw(-CAMERA_KEY_ROTATE_SPEED * cam_dt)
		if Input.is_action_just_pressed("camera_reset"):
			reset_camera_yaw()

	if not weapon_arsenal.is_empty() and not pad_view_held:
		if Input.is_action_just_pressed("weapon_next"):
			input_state.selected_weapon_index = (input_state.selected_weapon_index + 1) % weapon_arsenal.size()
		elif Input.is_action_just_pressed("weapon_prev"):
			input_state.selected_weapon_index = posmod(input_state.selected_weapon_index - 1, weapon_arsenal.size())

	if InputDeviceManager.is_using_gamepad():
		var raw_aim := Vector2(
			Input.get_joy_axis(InputDeviceManager.active_joypad_device, JOY_AXIS_RIGHT_X),
			Input.get_joy_axis(InputDeviceManager.active_joypad_device, JOY_AXIS_RIGHT_Y)
		)
		var aim_dz: float = SaveManager.get_gamepad_deadzone()
		var aim_sens: float = SaveManager.get_gamepad_aim_sensitivity()
		if raw_aim.length() > aim_dz:
			var aim_rot: Vector2 = rotate_input_by_camera_yaw(raw_aim, cam_yaw)
			var desired_dir := Vector3(aim_rot.x, 0.0, aim_rot.y).normalized()
			var dt: float = get_process_delta_time()
			var cur_yaw: float = atan2(_gamepad_aim_dir.x, _gamepad_aim_dir.z)
			var dst_yaw: float = atan2(desired_dir.x, desired_dir.z)
			var new_yaw: float = lerp_angle(cur_yaw, dst_yaw, clampf(dt * 12.0 * aim_sens, 0.0, 1.0))
			_gamepad_aim_dir = Vector3(sin(new_yaw), 0.0, cos(new_yaw)).normalized()
		elif input_state.move_input.length_squared() > 0.04:
			var move_dir := Vector3(input_state.move_input.x, 0.0, input_state.move_input.y).normalized()
			var cur_yaw_m: float = atan2(_gamepad_aim_dir.x, _gamepad_aim_dir.z)
			var dst_yaw_m: float = atan2(move_dir.x, move_dir.z)
			var new_yaw_m: float = lerp_angle(cur_yaw_m, dst_yaw_m, clampf(get_process_delta_time() * 9.0, 0.0, 1.0))
			_gamepad_aim_dir = Vector3(sin(new_yaw_m), 0.0, cos(new_yaw_m)).normalized()

		var assist_res: Dictionary = compute_soft_aim_assist_dir(_gamepad_aim_dir)
		var final_dir: Vector3 = assist_res["dir"]
		var target_dist: float = float(assist_res.get("target_dist", 9.0))
		is_aim_assist_active = bool(assist_res.get("assisted", false))
		input_state.aim_world_pos = global_position + final_dir * target_dist
		assisted_target_world_pos = input_state.aim_world_pos
	else:
		is_aim_assist_active = false
		input_state.aim_world_pos = _raycast_mouse_to_ground()


func compute_soft_aim_assist_dir(raw_dir: Vector3) -> Dictionary:
	var norm_dir := Vector3(raw_dir.x, 0.0, raw_dir.z)
	if norm_dir.length_squared() < 0.0001:
		norm_dir = Vector3.FORWARD
	else:
		norm_dir = norm_dir.normalized()

	var enabled: bool = SaveManager.is_aim_assist_enabled()
	var strength: float = SaveManager.get_aim_assist_strength()
	if not enabled or strength <= 0.01 or is_build_mode_active or not is_inside_tree():
		return {"dir": norm_dir, "assisted": false, "target_dist": 9.0}

	var tree: SceneTree = get_tree()
	if tree == null:
		return {"dir": norm_dir, "assisted": false, "target_dist": 9.0}

	var best_enemy: Node3D = null
	var best_score: float = -1.0
	var best_angle: float = AIM_ASSIST_CONE_RAD
	var best_dist: float = 9.0
	var best_dir: Vector3 = norm_dir

	for node: Node in tree.get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyBase
		if enemy == null or not is_instance_valid(enemy) or enemy.health <= 0.0:
			continue
		var to_e: Vector3 = enemy.global_position - global_position
		to_e.y = 0.0
		var dist: float = to_e.length()
		if dist < 0.5 or dist > AIM_ASSIST_MAX_RANGE:
			continue
		var e_dir: Vector3 = to_e / dist
		var dot_val: float = clampf(norm_dir.dot(e_dir), -1.0, 1.0)
		var ang: float = acos(dot_val)
		if ang > AIM_ASSIST_CONE_RAD:
			continue
		if not _has_aim_line_of_sight(enemy):
			continue
		var score: float = (1.0 - ang / AIM_ASSIST_CONE_RAD) * 0.75 + (1.0 - dist / AIM_ASSIST_MAX_RANGE) * 0.25
		if score > best_score:
			best_score = score
			best_enemy = enemy
			best_angle = ang
			best_dist = dist
			best_dir = e_dir

	if best_enemy == null:
		return {"dir": norm_dir, "assisted": false, "target_dist": 9.0}

	# Auxilio suave proporcional: corrige no maximo ~62% do angulo dentro do cone, nunca trava 100%
	var closeness: float = 1.0 - (best_angle / AIM_ASSIST_CONE_RAD)
	var blend_t: float = clampf(strength * (0.30 + 0.32 * closeness), 0.0, 0.62)
	var yaw_raw: float = atan2(norm_dir.x, norm_dir.z)
	var yaw_dst: float = atan2(best_dir.x, best_dir.z)
	var yaw_out: float = lerp_angle(yaw_raw, yaw_dst, blend_t)
	var assisted_dir := Vector3(sin(yaw_out), 0.0, cos(yaw_out)).normalized()
	return {"dir": assisted_dir, "assisted": true, "target_dist": best_dist}


func _has_aim_line_of_sight(target: Node3D) -> bool:
	var w3d := get_world_3d()
	if w3d == null or w3d.direct_space_state == null:
		return true
	var from_pos: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var to_pos: Vector3 = target.global_position + Vector3(0.0, 0.9, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, MASK_AIM_LOS)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	var hit: Dictionary = w3d.direct_space_state.intersect_ray(query)
	return hit.is_empty()


func _raycast_mouse_to_ground() -> Vector3:
	if camera_3d == null or not is_inside_tree():
		return global_position + Vector3.FORWARD * 6.0
	var vp: Viewport = get_viewport()
	if vp == null:
		return global_position + Vector3.FORWARD * 6.0
	var mouse_pos: Vector2 = vp.get_mouse_position()
	var ray_origin: Vector3 = camera_3d.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera_3d.project_ray_normal(mouse_pos)
	var w3d := get_world_3d()
	if w3d != null and w3d.direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 160.0, 1 | 2 | 8)
		q.collide_with_areas = false
		q.collide_with_bodies = true
		var hit_3d: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit_3d.is_empty():
			return hit_3d["position"] as Vector3
	var aim_plane := Plane(Vector3.UP, global_position.y + 0.9)
	var hit: Variant = aim_plane.intersects_ray(ray_origin, ray_dir)
	if hit is Vector3:
		return hit
	return global_position + Vector3.FORWARD * 6.0


func _update_local_camera(delta: float) -> void:
	if camera_rig == null:
		return
	camera_zoom_level = lerpf(camera_zoom_level, _target_zoom_level, minf(1.0, delta * 8.0))
	camera_yaw_rad = lerp_angle(camera_yaw_rad, _target_camera_yaw, minf(1.0, delta * 12.0)) if delta > 0.0 else _target_camera_yaw
	camera_rig.rotation.y = camera_yaw_rad
	var target_pos: Vector3 = global_position
	if life_state == LifeState.DEAD_WAITING_ROUND:
		target_pos = _get_spectator_target_position()
	else:
		var aim_offset: Vector3 = (get_aim_world_position() - global_position)
		aim_offset.y = 0.0
		if aim_offset.length() > 1.0:
			var max_lead: float = 7.0 if mounted_turret_uid > 0 else 4.5
			var lead_factor: float = 0.48 if mounted_turret_uid > 0 else 0.42
			target_pos += aim_offset.limit_length(max_lead) * lead_factor

	camera_rig.global_position = camera_rig.global_position.lerp(target_pos, minf(1.0, delta * 9.0))

	if camera_3d != null:
		var zoomed_local := Vector3(
			_camera_base_local_pos.x,
			_camera_base_local_pos.y * camera_zoom_level,
			_camera_base_local_pos.z * camera_zoom_level
		)
		camera_3d.fov = lerpf(36.0, 48.0, clampf((camera_zoom_level - 0.55) / 0.85, 0.0, 1.0))
		if _camera_trauma > 0.001:
			var shake: float = _camera_trauma * _camera_trauma * 0.45
			camera_3d.position = zoomed_local + Vector3(
				randf_range(-shake, shake),
				randf_range(-shake * 0.5, shake * 0.5),
				randf_range(-shake, shake)
			)
			_camera_trauma = maxf(0.0, _camera_trauma - delta * 2.8)
		else:
			camera_3d.position = zoomed_local


func _get_spectator_target_position() -> Vector3:
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("get_spectator_focus_position"):
		return match_world.call("get_spectator_focus_position")
	return Vector3.ZERO


func _process_timers(delta: float) -> void:
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	dash_cooldown_left = maxf(0.0, dash_cooldown_left - delta)
	equip_1_cooldown_left = maxf(0.0, equip_1_cooldown_left - delta)
	equip_2_cooldown_left = maxf(0.0, equip_2_cooldown_left - delta)
	_lava_text_cooldown = maxf(0.0, _lava_text_cooldown - delta)
	if _hazard_clear_timer > 0.0:
		_hazard_clear_timer -= delta
		if _hazard_clear_timer <= 0.0:
			var old_haz: StringName = active_hazard
			active_hazard = &""
			_hazard_move_mult = 1.0
			if not old_haz.is_empty():
				_notify_hazard_state_rpc.rpc_id(peer_id, old_haz, false)

	if is_reloading:
		_reload_timer -= delta
		if _reload_timer <= 0.0:
			is_reloading = false
			ammo_in_mag = max_ammo
			if active_weapon_index < _weapon_mags.size():
				_weapon_mags[active_weapon_index] = max_ammo

	if _dash_timer > 0.0:
		_dash_timer = maxf(0.0, _dash_timer - delta)


func _process_movement_and_aim(delta: float) -> void:
	if input_state == null:
		return

	var dash_just_pressed: bool = input_state.dash_pressed and not _prev_dash_pressed
	_prev_dash_pressed = input_state.dash_pressed

	if mounted_turret_uid > 0:
		var mw_mount := get_tree().get_first_node_in_group(&"match_world")
		var mounted_t: DefenseStructure = _find_structure_by_uid(mounted_turret_uid)
		if mounted_t == null or mounted_t.health <= 0.0:
			mounted_turret_uid = 0
		else:
			if dash_just_pressed and mw_mount != null and mw_mount.get("building_manager") != null:
				mw_mount.building_manager.dismount_player_server(peer_id)
			else:
				var back_dir := Vector3(sin(mounted_t.turret_yaw), 0.0, cos(mounted_t.turret_yaw))
				global_position = Vector3(
					mounted_t.global_position.x - back_dir.x * 1.15,
					mounted_t.global_position.y,
					mounted_t.global_position.z - back_dir.z * 1.15
				)
				velocity = Vector3.ZERO
				is_dashing = false
				var to_aim_m: Vector3 = input_state.aim_world_pos - global_position
				to_aim_m.y = 0.0
				if to_aim_m.length_squared() > 0.02:
					aim_yaw = atan2(to_aim_m.x, to_aim_m.z)
				return

	var move_vec := Vector3(input_state.move_input.x, 0.0, input_state.move_input.y)
	if move_vec.length() > 1.0:
		move_vec = move_vec.normalized()

	var map_speed_mult: float = 1.0
	var map_dash_mult: float = 1.0
	var mw_ref := get_tree().get_first_node_in_group(&"match_world")
	if mw_ref != null and mw_ref.get("map_root") != null:
		map_speed_mult = float(mw_ref.map_root.player_speed_multiplier)
		map_dash_mult = float(mw_ref.map_root.player_dash_cd_multiplier)

	if dash_just_pressed and dash_cooldown_left <= 0.0 and _dash_timer <= 0.0:
		_dash_timer = DASH_DURATION
		dash_cooldown_left = maxf(0.45, _get_roguelike_stat(&"player", &"dash_cd_mult", DASH_COOLDOWN) * map_dash_mult)
		if move_vec.length_squared() > 0.01:
			_dash_dir = move_vec.normalized()
		else:
			_dash_dir = Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
		if is_local_owner():
			AudioManager.play_sfx(&"dash", 0.08)
		_trigger_dash_fx_rpc.rpc(_dash_dir)

	var eff_speed: float = _get_roguelike_stat(&"player", &"move_speed_mult", MOVE_SPEED) * map_speed_mult * _hazard_move_mult
	is_dashing = _dash_timer > 0.0
	if is_dashing:
		var prog: float = clampf(1.0 - (_dash_timer / DASH_DURATION), 0.0, 1.0)
		var dash_spd: float = lerpf(DASH_SPEED * 1.12, eff_speed * 1.15, prog * prog)
		velocity.x = _dash_dir.x * dash_spd
		velocity.z = _dash_dir.z * dash_spd
	else:
		var target_vel := move_vec * eff_speed
		if input_state.is_using_simulated_input():
			velocity.x = target_vel.x
			velocity.z = target_vel.z
		else:
			var rate: float = MOVE_ACCEL if move_vec.length_squared() > 0.01 else MOVE_DECEL
			var horiz := Vector3(velocity.x, 0.0, velocity.z).move_toward(target_vel, rate * delta)
			velocity.x = horiz.x
			velocity.z = horiz.z

	if not is_on_floor():
		velocity.y = maxf(velocity.y - 28.0 * delta, -24.0)
	else:
		velocity.y = -0.5
	move_and_slide()
	if global_position.y < 0.0:
		global_position.y = 0.0

	var to_aim: Vector3 = input_state.aim_world_pos - global_position
	to_aim.y = 0.0
	if to_aim.length_squared() > 0.02:
		aim_yaw = atan2(to_aim.x, to_aim.z)


func _find_structure_by_uid(uid: int) -> DefenseStructure:
	if uid <= 0 or not is_inside_tree():
		return null
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var ds := node as DefenseStructure
		if ds != null and ds.structure_uid == uid:
			return ds
	return null


func _process_weapon(_delta: float) -> void:
	if input_state == null or weapon_arsenal.is_empty() or mounted_turret_uid > 0:
		return

	var requested_idx: int = clampi(input_state.selected_weapon_index, 0, weapon_arsenal.size() - 1)
	if requested_idx != active_weapon_index:
		if active_weapon_index < _weapon_mags.size():
			_weapon_mags[active_weapon_index] = ammo_in_mag
		active_weapon_index = requested_idx
		is_reloading = false
		_reload_timer = 0.0
		_fire_cooldown = 0.12
		_sync_active_weapon_ammo()

	var w_data: WeaponData = get_active_weapon_data()
	if w_data == null:
		return

	var reload_just_pressed: bool = input_state.reload_pressed and not _prev_reload_pressed
	_prev_reload_pressed = input_state.reload_pressed
	if reload_just_pressed and not is_reloading and ammo_in_mag < max_ammo:
		_start_reload(w_data)
		return

	if is_reloading:
		return

	if ammo_in_mag <= 0:
		_start_reload(w_data)
		return

	if input_state.is_firing and _fire_cooldown <= 0.0:
		_fire_weapon(w_data)


func _sync_active_weapon_ammo() -> void:
	var w_data: WeaponData = get_active_weapon_data()
	if w_data == null:
		return
	max_ammo = w_data.magazine_size
	if active_weapon_index < _weapon_mags.size():
		ammo_in_mag = _weapon_mags[active_weapon_index]
	else:
		ammo_in_mag = max_ammo


func _start_reload(w_data: WeaponData) -> void:
	is_reloading = true
	var base_reload: float = w_data.reload_duration if w_data != null else 1.5
	var reload_speed_mult: float = maxf(0.3, _get_roguelike_stat(&"weapon", &"reload_speed_mult", 1.0))
	_reload_timer = base_reload / reload_speed_mult


func _fire_weapon(w_data: WeaponData) -> void:
	ammo_in_mag -= 1
	if active_weapon_index < _weapon_mags.size():
		_weapon_mags[active_weapon_index] = ammo_in_mag
	var eff_rate: float = _get_roguelike_stat(&"weapon", &"fire_rate_mult", w_data.fire_rate)
	_fire_cooldown = 1.0 / maxf(0.1, eff_rate)

	var aim_dir := Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
	var spread_rad: float = deg_to_rad(w_data.spread_degrees)
	var yaw_jitter: float = randf_range(-spread_rad * 0.5, spread_rad * 0.5)
	var shot_dir: Vector3 = aim_dir.rotated(Vector3.UP, yaw_jitter)
	var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.12, 0.0) + shot_dir * 0.95
	if input_state != null and absf(input_state.aim_world_pos.y - global_position.y) >= 0.4:
		var target_pt: Vector3 = input_state.aim_world_pos + Vector3(0.0, 0.95, 0.0)
		var delta_3d: Vector3 = target_pt - spawn_pos
		var horiz_len: float = maxf(0.1, Vector2(delta_3d.x, delta_3d.z).length())
		var pitch_y: float = clampf(delta_3d.y / horiz_len, -0.78, 0.78)
		shot_dir = Vector3(shot_dir.x, pitch_y, shot_dir.z).normalized()

	var base_pierce: int = 2 if w_data.tags.has(&"perfuracao") else 0
	var pierce: int = maxi(0, roundi(_get_roguelike_stat(&"weapon", &"pierce_count", float(base_pierce))))
	var eff_damage: float = _get_roguelike_stat(&"weapon", &"damage_mult", w_data.base_damage)
	var apply_burn: bool = _has_roguelike_tag(&"burn_on_hit")
	var apply_shock: bool = _has_roguelike_tag(&"shock_on_hit")
	var apply_slow: bool = _has_roguelike_tag(&"slow_on_hit")

	var style: StringName = &"bullet"
	if w_data.id == &"plasma_rifle":
		style = &"plasma"
	elif w_data.id == &"grenade_launcher":
		style = &"grenade"
	elif w_data.id == &"sniper_rifle":
		style = &"sniper"

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_projectile_server"):
		match_world.call(
			"spawn_projectile_server",
			spawn_pos,
			shot_dir,
			w_data.projectile_speed,
			eff_damage,
			w_data.range_meters,
			true,
			peer_id,
			&"weapon",
			w_data.aoe_radius,
			pierce,
			style,
			apply_burn,
			apply_shock,
			apply_slow
		)

	_trigger_muzzle_fx_rpc.rpc(active_weapon_index)

	if ammo_in_mag <= 0:
		_start_reload(w_data)


func _process_equipments() -> void:
	if input_state == null:
		return

	var e1_just: bool = input_state.equip_1_pressed and not _prev_equip_1_pressed
	_prev_equip_1_pressed = input_state.equip_1_pressed
	if e1_just and equip_1_cooldown_left <= 0.0 and equip_slot_1_data != null:
		equip_1_cooldown_left = equip_slot_1_data.cooldown
		_throw_frag_grenade(equip_slot_1_data)

	var e2_just: bool = input_state.equip_2_pressed and not _prev_equip_2_pressed
	_prev_equip_2_pressed = input_state.equip_2_pressed
	if e2_just and equip_2_cooldown_left <= 0.0 and equip_slot_2_data != null:
		equip_2_cooldown_left = equip_slot_2_data.cooldown
		_deploy_portable_mine(equip_slot_2_data)


func _throw_frag_grenade(equip_data: EquipmentData) -> void:
	var aim_dir := Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
	var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.05, 0.0) + aim_dir * 0.9
	var target_dist: float = clampf(global_position.distance_to(get_aim_world_position()), 3.0, 18.0)

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_projectile_server"):
		match_world.call(
			"spawn_projectile_server",
			spawn_pos,
			aim_dir,
			24.0,
			equip_data.effect_power,
			target_dist,
			true,
			peer_id,
			&"equipment",
			equip_data.effect_radius,
			0,
			&"grenade"
		)


func _deploy_portable_mine(equip_data: EquipmentData) -> void:
	var forward_dir := Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
	var mine_pos := Vector3(global_position.x + forward_dir.x * 1.4, 0.0, global_position.z + forward_dir.z * 1.4)
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_mine_server"):
		match_world.call("spawn_mine_server", peer_id, mine_pos, equip_data)


func _process_interaction(delta: float) -> void:
	if input_state == null or not input_state.interact_held:
		interaction_progress = 0.0
		_revive_progress = 0.0
		_repair_accumulator = 0.0
		return

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world == null:
		return

	var downed_ally: PlayerSoldier = _find_nearest_downed_ally()
	if downed_ally != null:
		var revive_mult: float = maxf(0.3, _get_roguelike_stat(&"player", &"revive_speed_mult", 1.0))
		_revive_progress += delta / (REVIVE_DURATION / revive_mult)
		interaction_progress = clampf(_revive_progress, 0.0, 1.0)
		if _revive_progress >= 1.0:
			downed_ally.revive_by_ally(peer_id)
			_revive_progress = 0.0
			interaction_progress = 0.0
			if match_world.has_method("on_player_revived"):
				match_world.call("on_player_revived", peer_id, downed_ally.peer_id, downed_ally.global_position)
		return

	var near_relay := _find_nearest_active_relay()
	if near_relay != null:
		interaction_progress = clampf(near_relay.activation_progress, 0.01, 1.0)
		return

	var eff_repair_rate: float = _get_roguelike_stat(&"player", &"repair_speed_mult", REPAIR_RATE)

	var core_node := match_world.get_node_or_null("CoreMachine") as CoreMachine
	if core_node != null and core_node.needs_repair():
		if global_position.distance_to(core_node.global_position) <= REPAIR_RADIUS:
			var repaired: float = core_node.repair_hull(eff_repair_rate * delta)
			if repaired > 0.0:
				interaction_progress = core_node.hull / maxf(1.0, core_node.max_hull)
				_track_repair_reward(match_world, repaired, core_node.global_position)
				return

	var damaged_struct: DefenseStructure = _find_nearest_damaged_structure()
	if damaged_struct != null:
		var repaired_s: float = damaged_struct.repair_structure(eff_repair_rate * delta)
		if repaired_s > 0.0:
			interaction_progress = damaged_struct.health / maxf(1.0, damaged_struct.max_health)
			_track_repair_reward(match_world, repaired_s, damaged_struct.global_position)
			return

	var oc_struct: DefenseStructure = _find_nearest_overclockable_structure()
	if oc_struct != null and oc_struct.activate_overclock():
		interaction_progress = 1.0
		if match_world.has_method("spawn_floating_text_server"):
			match_world.call("spawn_floating_text_server", oc_struct.global_position, "SOBRECARGA!", Color(0.35, 0.92, 1.0))
		return

	interaction_progress = 0.0


func _track_repair_reward(match_world: Node, repaired_hp: float, world_pos: Vector3) -> void:
	_repair_accumulator += repaired_hp
	if match_world.has_method("on_structure_repaired"):
		match_world.call("on_structure_repaired", peer_id, repaired_hp, _repair_accumulator >= 25.0, world_pos)
	if _repair_accumulator >= 25.0:
		_repair_accumulator -= 25.0


func _find_nearest_downed_ally() -> PlayerSoldier:
	var best: PlayerSoldier = null
	var best_dist: float = REVIVE_RADIUS
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var ally := node as PlayerSoldier
		if ally == null or ally == self:
			continue
		if ally.life_state == LifeState.DOWNED:
			var d: float = global_position.distance_to(ally.global_position)
			if d <= best_dist:
				best_dist = d
				best = ally
	return best


func _find_nearest_active_relay() -> StoryRelay:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var best: StoryRelay = null
	var best_dist: float = StoryRelay.INTERACT_RADIUS
	for node: Node in tree.get_nodes_in_group(&"story_relays"):
		var r := node as StoryRelay
		if r == null or r.is_activated:
			continue
		var d: float = Vector2(global_position.x - r.global_position.x, global_position.z - r.global_position.z).length()
		if d <= best_dist and absf(global_position.y - r.global_position.y) <= 1.8:
			best_dist = d
			best = r
	return best


func _find_nearest_damaged_structure() -> DefenseStructure:
	var best: DefenseStructure = null
	var best_dist: float = REPAIR_RADIUS
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not s.needs_repair():
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= best_dist:
			best_dist = d
			best = s
	return best


func _find_nearest_overclockable_structure() -> DefenseStructure:
	var best: DefenseStructure = null
	var best_dist: float = REPAIR_RADIUS
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not s.can_overclock():
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= best_dist:
			best_dist = d
			best = s
	return best


func set_environmental_hazard(hazard_id: StringName, hold_duration: float, move_mult: float = 1.0) -> void:
	var changed: bool = (active_hazard != hazard_id)
	active_hazard = hazard_id
	_hazard_clear_timer = maxf(_hazard_clear_timer, hold_duration)
	_hazard_move_mult = clampf(move_mult, 0.4, 1.0)
	if changed and NetworkManager.is_host() and is_inside_tree():
		_notify_hazard_state_rpc.rpc_id(peer_id, hazard_id, true)


func apply_hazard_damage(amount: float, hazard_id: StringName = &"lava") -> void:
	if not NetworkManager.is_host() or life_state != LifeState.ALIVE or amount <= 0.0:
		return
	if _dash_timer > 0.0:
		return
	var mitigated: float = maxf(1.0, _get_roguelike_stat(&"player", &"damage_taken_mult", amount))
	health = maxf(0.0, health - mitigated)
	_notify_damage_fx_rpc.rpc_id(peer_id, 0.28)
	_notify_hazard_state_rpc.rpc_id(peer_id, hazard_id, true)
	if _lava_text_cooldown <= 0.0:
		_lava_text_cooldown = 1.15
		var mw := get_tree().get_first_node_in_group(&"match_world")
		if mw != null and mw.has_method("spawn_floating_text_server"):
			mw.call("spawn_floating_text_server", global_position + Vector3(0.0, 2.2, 0.0), "QUEIMANDO NA LAVA!", Color(1.0, 0.35, 0.08))
	if health <= 0.0:
		if mounted_turret_uid > 0:
			var mw2 := get_tree().get_first_node_in_group(&"match_world")
			if mw2 != null and mw2.get("building_manager") != null:
				mw2.building_manager.dismount_player_server(peer_id)
		life_state = LifeState.DOWNED
		downed_timer = DOWNED_DURATION
		interaction_progress = 0.0
		active_hazard = &""
		_hazard_move_mult = 1.0
		_emit_local_state_if_changed()


func apply_damage(amount: float, _attacker_peer_id: int = 0, _source_type: StringName = &"enemy") -> void:
	if not NetworkManager.is_host():
		return
	if life_state != LifeState.ALIVE or amount <= 0.0:
		return
	if _dash_timer > 0.0:
		return

	var mitigated: float = maxf(1.0, _get_roguelike_stat(&"player", &"damage_taken_mult", amount))
	health = maxf(0.0, health - mitigated)
	_notify_damage_fx_rpc.rpc_id(peer_id, 0.35)
	if health <= 0.0:
		if mounted_turret_uid > 0:
			var mw := get_tree().get_first_node_in_group(&"match_world")
			if mw != null and mw.get("building_manager") != null:
				mw.building_manager.dismount_player_server(peer_id)
		life_state = LifeState.DOWNED
		downed_timer = DOWNED_DURATION
		interaction_progress = 0.0
		_emit_local_state_if_changed()


func revive_by_ally(_reviver_peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	if life_state != LifeState.DOWNED:
		return
	life_state = LifeState.ALIVE
	health = max_health * 0.5
	downed_timer = 0.0
	interaction_progress = 0.0


func heal_health(amount: float) -> float:
	if not NetworkManager.is_host() or life_state != LifeState.ALIVE or amount <= 0.0:
		return 0.0
	var prev: float = health
	health = minf(max_health, health + amount)
	return health - prev


func revive_for_new_round(spawn_pos: Vector3) -> void:
	if not NetworkManager.is_host():
		return
	global_position = spawn_pos
	life_state = LifeState.ALIVE
	health = max_health
	downed_timer = 0.0
	for i: int in range(_weapon_mags.size()):
		var w: WeaponData = weapon_arsenal[i]
		_weapon_mags[i] = w.magazine_size if w != null else 30
	_sync_active_weapon_ammo()
	is_reloading = false
	interaction_progress = 0.0


func expire_downed_for_test() -> void:
	if NetworkManager.is_host() and life_state == LifeState.DOWNED:
		downed_timer = 0.0
		life_state = LifeState.DEAD_WAITING_ROUND


func _apply_player_color() -> void:
	var col: Color = get_player_color()
	if body_mesh != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.metallic = 0.25
		mat.roughness = 0.42
		body_mesh.material_override = mat

	if ground_ring != null:
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.albedo_color = Color(col.r, col.g, col.b, 0.85)
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ground_ring.material_override = rmat


func _refresh_weapon_mesh() -> void:
	if _last_visual_weapon_idx == active_weapon_index:
		return
	if _last_visual_weapon_idx >= 0:
		_weapon_switch_kick = 0.28
	_last_visual_weapon_idx = active_weapon_index
	if model_assault != null:
		model_assault.visible = (active_weapon_index == 0)
	if model_plasma != null:
		model_plasma.visible = (active_weapon_index == 1)
	if model_grenade != null:
		model_grenade.visible = (active_weapon_index == 2)
	if model_sniper != null:
		model_sniper.visible = (active_weapon_index == 3)


func refresh_roguelike_stats() -> void:
	if not NetworkManager.is_host():
		return
	var prev_max: float = max_health
	max_health = _get_roguelike_stat(&"player", &"max_hp_flat", 100.0)
	if max_health > prev_max and life_state == LifeState.ALIVE:
		health = minf(max_health, health + (max_health - prev_max))


func get_nearby_context_prompt(core_node: CoreMachine, my_scrap: int, using_gamepad: bool) -> String:
	if mounted_turret_uid > 0:
		var exit_key: String = "[X / B / A]" if using_gamepad else "[C / ESPAÇO]"
		return "OPERANDO TORRETA (+30%% CADÊNCIA • +15%% DANO) — %s para SAIR" % exit_key
	var interact_key: String = "[Y]" if using_gamepad else "[E]"
	var upgrade_key: String = "[B]" if using_gamepad else "[U]"
	var ctrl_key: String = "Segurar [X]" if using_gamepad else "[C]"
	if _find_nearest_downed_ally() != null:
		return "Segure %s para REANIMAR aliado abatido" % interact_key
	var near_relay := _find_nearest_active_relay()
	if near_relay != null:
		return "Segure %s para ATIVAR RELÉ DE COMUNICAÇÃO (%d%%)" % [interact_key, roundi(near_relay.activation_progress * 100.0)]
	if core_node != null and core_node.needs_repair() and global_position.distance_to(core_node.global_position) <= REPAIR_RADIUS:
		return "Segure %s para REPARAR o CORE (%.0f/%.0f)" % [interact_key, core_node.hull, core_node.max_hull]
	var dmg_s: DefenseStructure = _find_nearest_damaged_structure()
	if dmg_s != null:
		return "Segure %s para REPARAR %s" % [interact_key, dmg_s.structure_data.display_name if dmg_s.structure_data != null else "Estrutura"]
	var upg_s: DefenseStructure = find_nearest_upgradeable_structure()
	if upg_s != null:
		var cost: int = upg_s.get_upgrade_cost()
		var s_name: String = upg_s.structure_data.display_name if upg_s.structure_data != null else "Estrutura"
		var status_str: String = "%d Suc." % cost if my_scrap >= cost else "Falta %d" % (cost - my_scrap)
		var focus_hint: String = ""
		if not (upg_s is DefenseBarrier):
			var focus_btn: String = "[Y]" if using_gamepad else "[T]"
			focus_hint = " | %s Foco: %s" % [focus_btn, upg_s.get_target_priority_label()]
		var ctrl_hint: String = (" | %s Controlar" % ctrl_key) if upg_s.supports_manual_control() else ""
		var dism_hint: String = " | Segurar %s Desmontar (+%d)" % ["[B]" if using_gamepad else "[V]", upg_s.get_dismantle_refund()] if upg_s.owner_peer_id == peer_id else ""
		return "%s Evoluir %s (%s)%s%s%s" % [upgrade_key, s_name, status_str, focus_hint, ctrl_hint, dism_hint]
	var prio_s: DefenseStructure = find_nearest_turret_for_priority()
	if prio_s != null:
		var focus_btn2: String = "[Y]" if using_gamepad else "[T]"
		var ctrl_hint2: String = (" | %s Controlar" % ctrl_key) if prio_s.supports_manual_control() else ""
		var dism_hint2: String = " | Segurar %s Desmontar (+%d)" % ["[B]" if using_gamepad else "[V]", prio_s.get_dismantle_refund()] if prio_s.owner_peer_id == peer_id else ""
		return "%s Foco: %s%s%s" % [focus_btn2, prio_s.get_target_priority_label(), ctrl_hint2, dism_hint2]
	var oc_s: DefenseStructure = _find_nearest_overclockable_structure()
	if oc_s != null:
		return "Pressione %s para ativar SOBRECARGA da torreta" % interact_key
	return ""


func find_nearest_controllable_turret(radius: float = 5.2) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_dist: float = radius
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not s.supports_manual_control():
			continue
		if s.operator_peer_id > 0 and s.operator_peer_id != peer_id:
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= best_dist:
			best_dist = d
			best = s
	return best


func find_nearest_upgradeable_structure(radius: float = 5.0) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_dist: float = radius
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not s.can_upgrade():
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= best_dist:
			best_dist = d
			best = s
	return best


func find_nearest_turret_for_priority(radius: float = 5.0) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_dist: float = radius
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or s.health <= 0.0 or s is DefenseBarrier:
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= best_dist:
			best_dist = d
			best = s
	return best


func find_nearest_owned_structure(radius: float = 5.0) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_dist: float = radius
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or s.health <= 0.0 or s.owner_peer_id != peer_id:
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= best_dist:
			best_dist = d
			best = s
	return best


func _get_roguelike_stat(domain: StringName, stat_key: StringName, base_val: float) -> float:
	var tree: SceneTree = get_tree()
	if tree == null:
		return base_val
	var match_world := tree.get_first_node_in_group(&"match_world")
	if match_world == null:
		return base_val
	var rogue := match_world.get_node_or_null("MatchSystems/RoguelikeManager") as RoguelikeManager
	if rogue == null:
		return base_val
	return rogue.get_player_stat(peer_id, domain, stat_key, base_val)


func _has_roguelike_tag(tag: StringName) -> bool:
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var match_world := tree.get_first_node_in_group(&"match_world")
	if match_world == null:
		return false
	var rogue := match_world.get_node_or_null("MatchSystems/RoguelikeManager") as RoguelikeManager
	return rogue != null and rogue.player_has_tag(peer_id, tag)


static func compute_locomotion_gait(move_vec: Vector2, aim_yaw_rad: float, speed_ratio: float) -> Dictionary:
	if move_vec.length_squared() < 0.0001 or speed_ratio <= 0.01:
		return {
			"blend_2d": Vector2.ZERO,
			"fwd_dot": 0.0,
			"right_dot": 0.0,
			"speed_scale": 1.0,
			"mode": &"idle",
		}
	var aim_fwd := Vector2(sin(aim_yaw_rad), cos(aim_yaw_rad))
	var aim_right := Vector2(cos(aim_yaw_rad), -sin(aim_yaw_rad))
	var m_dir: Vector2 = move_vec.normalized()
	var fwd_dot: float = m_dir.dot(aim_fwd)
	var right_dot: float = m_dir.dot(aim_right)
	var sr: float = clampf(speed_ratio, 0.0, 1.0)
	var mode: StringName = &"forward"
	var spd_scale: float = clampf(sr * 0.78, 0.56, 0.86)
	if fwd_dot < -0.30:
		mode = &"backward"
		spd_scale = -clampf(sr * 0.68, 0.48, 0.74)
	elif absf(right_dot) > 0.65 and absf(fwd_dot) < 0.45:
		mode = &"strafe"
		spd_scale = clampf(sr * 0.66, 0.48, 0.72)
	return {
		"blend_2d": Vector2(right_dot, fwd_dot) * sr,
		"fwd_dot": fwd_dot,
		"right_dot": right_dot,
		"speed_scale": spd_scale,
		"mode": mode,
	}


func _update_visuals(delta: float) -> void:
	_refresh_weapon_mesh()

	# Velocidade suavizada independente do FPS (elimina tremor Idle <-> Run entre frames de física e render)
	var moved_vec := Vector2(global_position.x - _prev_visual_pos.x, global_position.z - _prev_visual_pos.z)
	_prev_visual_pos = global_position
	var target_vel := Vector2.ZERO
	if NetworkManager.is_host():
		target_vel = Vector2(velocity.x, velocity.z)
	else:
		_disp_accum += moved_vec
		_disp_time += maxf(0.0, delta)
		if _disp_time >= 0.05:
			_last_disp_vel = _disp_accum / _disp_time
			_disp_accum = Vector2.ZERO
			_disp_time = 0.0
		target_vel = _last_disp_vel

	if delta > 0.0:
		_smoothed_move_vel = _smoothed_move_vel.lerp(target_vel, minf(1.0, delta * 12.0))
	else:
		_smoothed_move_vel = target_vel

	var smooth_speed: float = _smoothed_move_vel.length()
	if smooth_speed > 0.75:
		_is_locomoting = true
	elif smooth_speed < 0.30:
		_is_locomoting = false

	var dashing_vis: bool = is_dashing or _dash_timer > 0.0
	if dashing_vis and not DisplayServer.get_name().to_lower().contains("headless"):
		_dash_afterimage_timer -= delta
		if _dash_afterimage_timer <= 0.0:
			_dash_afterimage_timer = 0.075
			_spawn_dash_afterimage()
	else:
		_dash_afterimage_timer = 0.0

	var gait: Dictionary = compute_locomotion_gait(
		_smoothed_move_vel,
		aim_yaw,
		clampf(smooth_speed / MOVE_SPEED, 0.0, 1.0) if (_is_locomoting and delta > 0.0) else 0.0
	)
	if _has_external_soldier and _soldier_anim_tree != null and life_state == LifeState.ALIVE and not dashing_vis and mounted_turret_uid <= 0 and interaction_progress <= 0.02:
		if not _soldier_anim_tree.active:
			_soldier_anim_tree.active = true
		var want_b2: Vector2 = gait["blend_2d"] as Vector2
		_locomotion_blend_2d = _locomotion_blend_2d.lerp(want_b2, minf(1.0, delta * 10.0)) if delta > 0.0 else want_b2
		_soldier_anim_tree.set("parameters/Locomotion/blend_position", _locomotion_blend_2d)
	elif _has_external_soldier and _soldier_anim_player != null:
		if _soldier_anim_tree != null:
			_soldier_anim_tree.active = false
		var firing_now: bool = (input_state != null and input_state.is_firing) or mounted_turret_uid > 0
		if life_state == LifeState.DOWNED:
			AssetSwapHelper.play_best_animation(_soldier_anim_player, ["Death", "Idle_Neutral", "Idle"], false, 0.16, 1.0)
		elif dashing_vis:
			AssetSwapHelper.play_best_animation(_soldier_anim_player, ["Roll", "Run"], true, 0.06, 1.65)
		elif mounted_turret_uid > 0:
			AssetSwapHelper.play_best_animation(_soldier_anim_player, ["Interact", "Idle_Gun_Pointing", "Idle"], true, 0.12, 1.0)
		elif interaction_progress > 0.02:
			AssetSwapHelper.play_best_animation(_soldier_anim_player, ["Interact", "Idle_Gun_Pointing", "Idle"], true, 0.14, 1.0)
		elif _is_locomoting:
			var gait_mode: StringName = gait.get("mode", &"forward")
			var spd_scale: float = float(gait["speed_scale"])
			var anim_list: Array[String] = ["Run_Shoot" if firing_now else "Run", "Run_Gun", "Run_Shoot", "Walk"]
			if gait_mode == &"strafe" or gait_mode == &"backward" or smooth_speed < 4.2:
				anim_list = ["Walk", "Run"]
				spd_scale = clampf(smooth_speed / 3.8, 0.65, 1.05) * (-0.82 if gait_mode == &"backward" else 1.0)
			else:
				spd_scale = clampf((smooth_speed / MOVE_SPEED) * 0.78, 0.64, 0.84)
			AssetSwapHelper.play_best_animation(_soldier_anim_player, anim_list, true, 0.22, spd_scale)
		elif firing_now:
			AssetSwapHelper.play_best_animation(_soldier_anim_player, ["Idle_Gun_Shoot", "Gun_Shoot", "Idle_Gun_Pointing", "Idle"], true, 0.14, 1.0)
		else:
			AssetSwapHelper.play_best_animation(_soldier_anim_player, ["Idle_Gun_Pointing", "Idle_Neutral", "Idle"], true, 0.20, 1.0)
	else:
		if _is_locomoting and life_state == LifeState.ALIVE:
			_walk_cycle += delta * 14.0
			var swing: float = sin(_walk_cycle) * 0.48
			if leg_left != null:
				leg_left.rotation.x = swing
			if leg_right != null:
				leg_right.rotation.x = -swing
		else:
			if leg_left != null:
				leg_left.rotation.x = lerpf(leg_left.rotation.x, 0.0, minf(1.0, delta * 12.0))
			if leg_right != null:
				leg_right.rotation.x = lerpf(leg_right.rotation.x, 0.0, minf(1.0, delta * 12.0))

	if _lava_fire_particles != null:
		_lava_fire_particles.emitting = (active_hazard == &"lava" and life_state == LifeState.ALIVE)

	# Muzzle flash, recuo da arma e inclinação tática durante recarga / idle
	if _muzzle_flash_timer > 0.0:
		_muzzle_flash_timer = maxf(0.0, _muzzle_flash_timer - delta)
	if muzzle_flash != null:
		muzzle_flash.visible = _muzzle_flash_timer > 0.0
	if muzzle_light != null:
		# Etapa 16.1: luz do cano desativada (piscava a cada disparo); o flash agora é só emissivo/bloom
		muzzle_light.visible = false
		muzzle_light.light_energy = 0.0
	_idle_breath_t += delta * 2.6
	_weapon_switch_kick = maxf(0.0, _weapon_switch_kick - delta * 2.4)
	var want_dip: float = 0.34 if is_reloading else 0.0
	_reload_anim_dip = lerpf(_reload_anim_dip, want_dip, minf(1.0, delta * 12.0))
	if weapon_rig != null:
		_recoil_offset = maxf(0.0, _recoil_offset - delta * 1.3)
		if _weapon_attached_to_bone:
			var breath_y: float = sin(_idle_breath_t) * 0.015 * weapon_rig.scale.y if not _is_locomoting else 0.0
			weapon_rig.position = _weapon_base_pos - Vector3(0.0, -breath_y, _recoil_offset * weapon_rig.scale.z * 0.48)
			weapon_rig.rotation = _weapon_base_rot + Vector3(_reload_anim_dip + _weapon_switch_kick, 0.0, 0.0)
		else:
			weapon_rig.position = _weapon_base_pos - Vector3(0.0, 0.0, _recoil_offset)
			weapon_rig.rotation.x = _weapon_base_rot.x + _reload_anim_dip + _weapon_switch_kick

	if ground_ring != null:
		ground_ring.visible = life_state != LifeState.DEAD_WAITING_ROUND

	if visual_rig != null:
		var target_yaw: float = aim_yaw
		if dashing_vis and _smoothed_move_vel.length_squared() > 0.04:
			target_yaw = atan2(_smoothed_move_vel.x, _smoothed_move_vel.y)
		visual_rig.rotation.y = lerp_angle(visual_rig.rotation.y, target_yaw, minf(1.0, delta * 18.0)) if delta > 0.0 else target_yaw
		visual_rig.visible = life_state != LifeState.DEAD_WAITING_ROUND
		if life_state == LifeState.DOWNED:
			visual_rig.position.y = -0.35
			visual_rig.rotation.x = deg_to_rad(68.0)
			visual_rig.rotation.z = 0.0
		else:
			visual_rig.position.y = 0.0
			var want_lean_x: float = 0.22 if dashing_vis else 0.0
			var want_lean_z: float = 0.0
			if not dashing_vis and _is_locomoting and delta > 0.0:
				var move_n := Vector3(_smoothed_move_vel.x, 0.0, _smoothed_move_vel.y).normalized()
				var right_v := Vector3(cos(aim_yaw), 0.0, -sin(aim_yaw))
				var fwd_v := Vector3(sin(aim_yaw), 0.0, cos(aim_yaw))
				want_lean_x = clampf(move_n.dot(fwd_v) * 0.11, -0.11, 0.11)
				want_lean_z = clampf(-move_n.dot(right_v) * 0.14, -0.14, 0.14)
			_visual_lean_x = lerpf(_visual_lean_x, want_lean_x, minf(1.0, delta * 14.0))
			_visual_lean_z = lerpf(_visual_lean_z, want_lean_z, minf(1.0, delta * 14.0))
			visual_rig.rotation.x = _visual_lean_x
			visual_rig.rotation.z = _visual_lean_z

	if status_label != null:
		if life_state == LifeState.DOWNED:
			status_label.text = "%s [ABATIDO: %.0fs]" % [display_name, downed_timer]
			status_label.modulate = Color(1.0, 0.35, 0.25)
		elif life_state == LifeState.DEAD_WAITING_ROUND:
			status_label.text = ""
		else:
			status_label.text = display_name
			status_label.modulate = get_player_color()


func _emit_local_state_if_changed() -> void:
	if _last_emitted_state != life_state or absf(_last_emitted_timer - downed_timer) >= 0.2:
		_last_emitted_state = life_state
		_last_emitted_timer = downed_timer
		EventBus.player_life_state_changed.emit(peer_id, life_state, downed_timer)


func _parse_peer_id_from_name(node_name: String) -> int:
	var stripped: String = node_name.trim_prefix("Player_")
	if stripped.is_valid_int():
		return maxi(1, stripped.to_int())
	return 1


@rpc("authority", "call_local", "unreliable")
func _trigger_muzzle_fx_rpc(w_idx: int) -> void:
	_muzzle_flash_timer = 0.055
	_recoil_offset = 0.14
	if _muzzle_star_rig != null:
		_muzzle_star_rig.rotation.z = randf_range(0.0, TAU)
	var sfx_ids: Array[StringName] = [&"weapon_assault", &"weapon_plasma", &"weapon_grenade", &"weapon_sniper"]
	var sfx_id: StringName = sfx_ids[clampi(w_idx, 0, sfx_ids.size() - 1)]
	if is_local_owner():
		var trauma: float = 0.16 if w_idx >= 2 else 0.07
		add_camera_trauma(trauma)
		AudioManager.play_sfx(sfx_id, 0.07)
	else:
		AudioManager.play_sfx_3d(sfx_id, global_position, 0.08)


@rpc("authority", "call_local", "unreliable")
func _notify_damage_fx_rpc(trauma: float) -> void:
	if is_local_owner():
		add_camera_trauma(trauma)
		EventBus.local_player_damaged.emit(trauma)


@rpc("authority", "call_local", "reliable")
func _notify_hazard_state_rpc(hazard_id: StringName, active: bool) -> void:
	active_hazard = hazard_id if active else &""
	if is_local_owner():
		EventBus.local_hazard_state_changed.emit(hazard_id, active)
		if active and hazard_id == &"lava":
			AudioManager.play_sfx(&"hit", 0.14)


@rpc("authority", "call_local", "unreliable")
func _trigger_dash_fx_rpc(dash_dir: Vector3) -> void:
	if is_local_owner():
		add_camera_trauma(0.09)
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var pcol: Color = get_player_color()
	var puff := ExplosionVFX.new()
	parent_fx.add_child(puff)
	puff.setup(global_position + Vector3(0.0, 0.2, 0.0), 1.1, Color(pcol.r, pcol.g, pcol.b, 0.42), 0.18)
	var sparks := HitSparkVFX.new()
	parent_fx.add_child(sparks)
	sparks.setup(global_position + Vector3(0.0, 0.45, 0.0) - dash_dir * 0.3, pcol, 6)


func _spawn_dash_afterimage() -> void:
	var parent_fx: Node = get_parent()
	if parent_fx == null:
		return
	var ghost := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.34
	cap.height = 1.45
	ghost.mesh = cap
	ghost.global_position = global_position + Vector3(0.0, 0.85, 0.0)
	ghost.rotation.y = visual_rig.rotation.y if visual_rig != null else aim_yaw
	ghost.rotation.x = 0.25
	var pcol: Color = get_player_color()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(pcol.r, pcol.g, pcol.b, 0.42)
	ghost.material_override = mat
	parent_fx.add_child(ghost)
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.tween_callback(ghost.queue_free)
