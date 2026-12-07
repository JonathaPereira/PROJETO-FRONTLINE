class_name PlayerSoldier
extends CharacterBody3D
## Controlador do soldado em campo (1 a 4 jogadores) com visual composto estilizado,
## animação procedural de corrida/recuo, muzzle flash e câmera individual com shake leve.

enum LifeState {
	ALIVE,
	DOWNED,
	DEAD_WAITING_ROUND,
}

enum CameraMode {
	ISOMETRIC,
	FPS,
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
const MAX_STAMINA: float = 100.0
const SPRINT_SPEED_MULT: float = 1.45
const SPRINT_DRAIN: float = 24.0
const STAMINA_REGEN: float = 30.0
const SPRINT_RESERVE: float = 22.0
const JUMP_SPEED: float = 7.9
const JUMP_COYOTE: float = 0.10
const CROUCH_HEIGHT: float = 1.17
const CROUCH_EYE_HEIGHT: float = 1.12
const CROUCH_SPEED_MULT: float = 0.56
const PAD_INTERACT_HOLD: float = 0.24
const WEAPON_SLOT_ACTIONS: Array[StringName] = [&"weapon_slot_1", &"weapon_slot_2", &"weapon_slot_3", &"weapon_slot_4"]
const MAX_EQUIPPED_WEAPONS: int = 2
const SECONDARY_WEAPON_COST: int = 120
const WEAPON_PISTOL_INDEX: int = 4
const WEAPON_ELEM_NONE: int = 0
const WEAPON_ELEM_BURN: int = 1
const WEAPON_ELEM_SHOCK: int = 2
const WEAPON_ELEM_CRYO: int = 3
const MARKSMAN_MAX_STACKS: int = 8
const MARKSMAN_DECAY_WINDOW: float = 6.5
const MARKSMAN_DAMAGE_PER_STACK: float = 0.04
const MARKSMAN_CRIT_SCRAP_BONUS: int = 6
const MARKSMAN_KILL_COOLDOWN_REFUND: float = 1.25
const MARKSMAN_CRIT_COOLDOWN_REFUND: float = 2.0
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
const FPS_EYE_HEIGHT: float = 1.68
const FPS_PITCH_MIN_RAD: float = -1.256637 # -72 deg
const FPS_PITCH_MAX_RAD: float = 1.308997 # +75 deg
const FPS_MOUSE_BASE_SENS: float = 0.0024
const FPS_GAMEPAD_YAW_SPEED: float = 2.65
const FPS_GAMEPAD_PITCH_SPEED: float = 1.95
const FPS_AIM_ASSIST_CONE_RAD: float = 0.122173 # 7 deg
const FPS_CAMERA_NEAR: float = 0.08
const SNIPER_ZOOM_LEVELS: Array[float] = [4.0, 6.0, 8.0, 10.0, 12.0]
const SNIPER_ZOOM_FOV_MULTS: Array[float] = [0.56, 0.44, 0.34, 0.25, 0.18]

@export var weapon_arsenal: Array[WeaponData] = [
	preload("res://src/data/resources/weapons/assault_rifle.tres"),
	preload("res://src/data/resources/weapons/plasma_rifle.tres"),
	preload("res://src/data/resources/weapons/grenade_launcher.tres"),
	preload("res://src/data/resources/weapons/sniper_rifle.tres"),
	preload("res://src/data/resources/weapons/tactical_pistol.tres"),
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
var unlocked_weapon_mask: int = 1
var weapon_visual_tier: int = 0
var weapon_element_mode: int = 0
var weapon_element_packed: int = 0
var grenade_element_mode: int = 0 # 0=AUTO/FRAG, 1=FOGO, 2=CHOQUE, 3=CRIO
var flashlight_enabled: bool = false
var _fps_flashlight: SpotLight3D = null
var _world_flashlight: SpotLight3D = null
var _world_flashlight_cone: MeshInstance3D = null
var _flashlight_auto_checked: bool = false
var _model_pistol: Node3D = null
var marksman_streak: int = 0
var marksman_timer: float = 0.0
var ammo_in_mag: int = 30
var max_ammo: int = 30
var is_reloading: bool = false
var dash_cooldown_left: float = 0.0
var equip_1_cooldown_left: float = 0.0
var equip_2_cooldown_left: float = 0.0
var equipment_cooldown_multiplier: float = 1.0
var interaction_progress: float = 0.0
var is_build_mode_active: bool = false
var mounted_turret_uid: int = 0
var is_dashing: bool = false
var stamina: float = MAX_STAMINA
var is_sprinting: bool = false
var _audio_last_feet: Vector3 = Vector3.INF
var _audio_grounded: bool = false
var _audio_surface: StringName = &"concrete"
var _audio_step_distance: float = 0.0
var _audio_step_cooldown: float = 0.0
var _audio_quiet_time: float = 0.0
var _audio_step_variant: int = 0
var _empty_trigger_held: bool = false
var is_crouched: bool = false:
	set(value):
		if is_crouched != value:
			is_crouched = value
			_apply_posture_capsule()

# Nado, Mergulho e Oxigênio (Etapa 71 — replicados via ServerSync)
const WATER_SHALLOW_DEPTH: float = 0.18
const WATER_SWIM_DEPTH: float = 1.12
const WATER_SHALLOW_SPEED_MULT: float = 0.78
const SWIM_SPEED: float = 5.4
const SWIM_SPRINT_MULT: float = 1.24
const SWIM_VERTICAL_SPEED: float = 3.8
const SWIM_DRAG: float = 4.6
const SWIM_BUOYANCY: float = 0.75
const SWIM_SURFACE_LEDGE_JUMP: float = 7.6
const MAX_OXYGEN: float = 100.0
const OXYGEN_DRAIN_PER_SEC: float = 7.5
const OXYGEN_REGEN_PER_SEC: float = 28.0
const DROWNING_DPS: float = 6.0

var is_in_water: bool = false
var is_swimming: bool = false
var is_submerged: bool = false
var oxygen: float = MAX_OXYGEN
var water_surface_y: float = 0.0

var _active_water_volumes: Array[Node] = []
var _manual_water_override: bool = false
var _swim_cycle: float = 0.0
var _swim_stroke_audio_cd: float = 0.0
var _camera_underwater_active: bool = false
var _saved_fog_color: Color = Color.BLACK
var _saved_fog_density: float = 0.0
var _saved_fog_enabled: bool = false
var _underwater_fog_overridden: bool = false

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
var camera_mode: int = CameraMode.ISOMETRIC
var fps_yaw_rad: float = deg_to_rad(DEFAULT_CAMERA_YAW_DEG)
var fps_pitch_rad: float = -0.08
var fps_fov_deg: float = 82.0
var fps_camera_rig: Node3D = null
var fps_camera_3d: Camera3D = null
var fps_viewmodel_rig: FPSViewmodelRig = null
var is_ads_active: bool = false
var _post_build_fire_lock: float = 0.0
var _dash_fov_boost: float = 0.0
var _sprint_fov_boost: float = 0.0
var _stamina_regen_delay: float = 0.0
var _sprint_exhausted: bool = false
var _coyote_left: float = 0.0
var _last_jump_sequence: int = 0
var _pad_sprint: bool = false
var _pad_l3_held: bool = false
var _pad_r3_held: bool = false
var _pad_interact_time: float = 0.0
var _standing_capsule: CapsuleShape3D = null
var _crouch_capsule: CapsuleShape3D = null
var _standing_capsule_y: float = 0.85
var sniper_zoom_index: int = 2
var _sniper_fov_mult_cur: float = 0.34
var last_shot_muzzle_pos: Vector3 = Vector3.ZERO
var last_shot_dir: Vector3 = Vector3.FORWARD
var last_shot_fx_seq: int = 0
var last_shot_fx_weapon_idx: int = -1
var last_shot_fx_muzzle_pos: Vector3 = Vector3.ZERO
var last_shot_fx_sfx_id: StringName = &""
var last_shot_fx_tick_msec: int = 0

# Estado visual e animação
var _walk_cycle: float = 0.0
var _muzzle_flash_timer: float = 0.0
var _recoil_offset: float = 0.0
var _shot_recoil: float = 0.0
var _shot_recoil_weapon: int = -1
var _field_scanner: HandheldScanner
var _field_scanner_mount: Node3D
var _field_scanner_left: float = 0.0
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
var _reload_visual_duration: float = 0.0
var _reload_visual_elapsed: float = 0.0
var _reload_visual_weapon: int = -1
var _reload_visual_cue_mask: int = 0
var _reload_visual_progress: float = 0.0
var _reload_arm_influence: float = 0.0
var _reload_arm_ik: TwoBoneIK3D = null
var _reload_left_hand: Marker3D = null
var _world_reload_magazines: Dictionary[int, Node3D] = {}
var _world_magazine_rests: Dictionary[int, Vector3] = {}
var _world_magazine_in_motion: int = -1
var _world_reload_bolt: Node3D = null
var _world_bolt_rest_z: float = 0.0
var _idle_breath_t: float = 0.0
var active_hazard: StringName = &""
var _hazard_clear_timer: float = 0.0
var _hazard_move_mult: float = 1.0
var _lava_text_cooldown: float = 0.0
var _lava_fire_particles: CPUParticles3D = null
var _hazard_ring_mesh: MeshInstance3D = null
var _world_evo_node: Node3D = null
var _world_evo_mat: StandardMaterial3D = null
var _last_applied_weapon_tier: int = -1
var _last_applied_weapon_elem: int = -1

@onready var input_state: PlayerInputState = $InputState
@onready var server_sync: MultiplayerSynchronizer = $ServerSync
@onready var ground_ring: MeshInstance3D = $GroundRing
@onready var visual_rig: Node3D = $VisualRig
@onready var _body_collision: CollisionShape3D = $CollisionShape3D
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
			^".:stamina",
			^".:oxygen",
			^".:water_surface_y",
			^".:equip_1_cooldown_left",
			^".:equip_2_cooldown_left",
			^".:equipment_cooldown_multiplier",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		for prop: NodePath in [
			^".:health",
			^".:max_health",
			^".:life_state",
			^".:active_weapon_index",
			^".:unlocked_weapon_mask",
			^".:weapon_visual_tier",
			^".:weapon_element_mode",
			^".:weapon_element_packed",
			^".:grenade_element_mode",
			^".:flashlight_enabled",
			^".:marksman_streak",
			^".:marksman_timer",
			^".:ammo_in_mag",
			^".:max_ammo",
			^".:is_reloading",
			^".:color_index",
			^".:display_name",
			^".:interaction_progress",
			^".:mounted_turret_uid",
			^".:is_dashing",
			^".:is_sprinting",
			^".:is_crouched",
			^".:is_in_water",
			^".:is_swimming",
			^".:is_submerged",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = config


func _ready() -> void:
	_standing_capsule = _body_collision.shape as CapsuleShape3D
	_crouch_capsule = _standing_capsule.duplicate() as CapsuleShape3D
	_crouch_capsule.height = CROUCH_HEIGHT
	_standing_capsule_y = _body_collision.position.y
	_apply_posture_capsule()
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
		camera_3d.cull_mask = 0xFFFFF & ~FPSViewmodelBuilder.VIEWMODEL_RENDER_LAYER_BIT
		camera_3d.current = is_local_owner() and not DisplayServer.get_name().to_lower().contains("headless")
	camera_yaw_rad = camera_rig.rotation.y if camera_rig != null else deg_to_rad(DEFAULT_CAMERA_YAW_DEG)
	_target_camera_yaw = camera_yaw_rad
	fps_fov_deg = SaveManager.get_fps_fov()
	_setup_fps_camera_rig()
	if is_local_owner():
		fps_viewmodel_rig = FPSViewmodelRig.new()
		fps_viewmodel_rig.name = "FPSViewmodelRig"
		add_child(fps_viewmodel_rig)
	if not DisplayServer.get_name().to_lower().contains("headless") and is_local_owner() and SaveManager.is_fps_camera_mode():
		set_camera_mode(CameraMode.FPS, false)

	_apply_player_color()
	if is_local_owner() and input_state != null:
		if is_weapon_unlocked(active_weapon_index):
			input_state.selected_weapon_index = active_weapon_index
	_refresh_weapon_mesh()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_attach_soldier_and_weapons()
	_update_visuals(0.0)


func _exit_tree() -> void:
	if is_local_owner() and not DisplayServer.get_name().to_lower().contains("headless"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _camera_underwater_active:
		_camera_underwater_active = false
		AudioManager.set_underwater_filter(false)
		_apply_underwater_environment_fog(false)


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

			if skel != null and weapon_rig != null:
				_setup_reload_arm_ik(skel)
				for name_candidate: String in ["Hand.L", "mixamorig_LeftHand", "mixamorig:LeftHand", "LeftHand"]:
					if skel.find_bone(name_candidate) >= 0:
						var mount := BoneAttachment3D.new()
						mount.bone_name = name_candidate
						skel.add_child(mount)
						_field_scanner_mount = mount
						break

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
		if w_node == model_assault and inbox_w.is_empty():
			_attach_world_assault()
			continue
		var w_path: String = inbox_w if not inbox_w.is_empty() else str(wspec["default"])
		var w_holder := AssetSwapHelper.attach_fitted_model(w_node, w_path, wspec["dim"] as Vector3, true, -PI * 0.5, -0.04, true)
		if w_holder != null and inbox_w.is_empty():
			IndustrialRigBuilder.polish_weapon_pbr(w_holder, wspec["accent"] as Color)
		if w_holder != null and w_node == model_sniper:
			var magazine := w_holder.find_child("Magazine_Sniper", true, false) as Node3D
			if magazine != null:
				_world_reload_magazines[3] = magazine
				_world_magazine_rests[3] = magazine.position

	_upgrade_muzzle_flash_star()
	_build_world_pistol_model()
	_build_world_weapon_evo_accent()
	if is_local_owner() and is_fps_mode():
		_apply_local_fps_body_visibility(true)


func _attach_world_assault() -> void:
	var scene := load("res://assets/models/weapons/m4a1_textured.glb") as PackedScene
	var rifle := scene.instantiate() as Node3D
	for part: Node in model_assault.get_children():
		if part is GeometryInstance3D:
			(part as GeometryInstance3D).hide()
	model_assault.add_child(rifle)
	rifle.rotation.y = PI
	rifle.position = Vector3(0.0, 0.015, 0.255)
	rifle.scale = Vector3.ONE * 1.10
	var magazine := rifle.find_child("Magazine", true, false) as Node3D
	if magazine != null:
		_world_reload_magazines[0] = magazine
		_world_magazine_rests[0] = magazine.position
	_world_reload_bolt = rifle.find_child("Charging_Handle", true, false) as Node3D
	if _world_reload_bolt != null:
		_world_bolt_rest_z = _world_reload_bolt.position.z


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


func _setup_reload_arm_ik(skeleton: Skeleton3D) -> void:
	_reload_arm_ik = TwoBoneIK3D.new()
	_reload_arm_ik.name = "ReloadArms"
	skeleton.add_child(_reload_arm_ik)
	_reload_arm_ik.active = false
	for side: String in ["Left", "Right"]:
		# An attached weapon follows the right hand. Solving that hand against its own weapon would create feedback.
		if side == "Right" and _weapon_attached_to_bone:
			continue
		var short_side: String = side.left(1)
		var hand: int = -1
		for i: int in skeleton.get_bone_count():
			var bone: String = skeleton.get_bone_name(i)
			if bone.ends_with(side + "Hand") or bone == "Hand." + short_side:
				hand = i
				break
		if hand < 0:
			continue
		var elbow: int = skeleton.get_bone_parent(hand)
		if elbow < 0:
			continue
		var shoulder: int = skeleton.get_bone_parent(elbow)
		if shoulder < 0:
			continue

		var target := Marker3D.new()
		target.name = "Reload%sWrist" % side
		weapon_rig.add_child(target)
		var pole := Marker3D.new()
		pole.name = "Reload%sElbow" % side
		visual_rig.add_child(pole)
		pole.position = Vector3(0.73 if side == "Left" else -0.73, 0.98, -0.14)
		if side == "Left":
			_reload_left_hand = target
		else:
			target.position = Vector3(-0.045, -0.13, 0.025)

		var chain: int = _reload_arm_ik.setting_count
		_reload_arm_ik.setting_count += 1
		_reload_arm_ik.set_root_bone(chain, shoulder)
		_reload_arm_ik.set_middle_bone(chain, elbow)
		_reload_arm_ik.set_end_bone(chain, hand)
		_reload_arm_ik.set_target_node(chain, _reload_arm_ik.get_path_to(target))
		_reload_arm_ik.set_pole_node(chain, _reload_arm_ik.get_path_to(pole))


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
	if is_fps_mode():
		return fps_yaw_rad
	if camera_rig != null:
		return camera_rig.rotation.y
	return camera_yaw_rad


func is_fps_mode() -> bool:
	return camera_mode == CameraMode.FPS


func get_active_camera() -> Camera3D:
	if is_fps_mode() and fps_camera_3d != null:
		return fps_camera_3d
	return camera_3d


func get_ads_blend() -> float:
	if fps_viewmodel_rig != null:
		return fps_viewmodel_rig.ads_blend
	return 1.0 if is_ads_active else 0.0


func arm_post_build_fire_lock(sec: float = 0.18) -> void:
	_post_build_fire_lock = maxf(_post_build_fire_lock, sec)


func get_mounted_turret() -> DefenseStructure:
	if mounted_turret_uid <= 0 or not is_inside_tree():
		return null
	return _find_structure_by_uid(mounted_turret_uid)


func set_camera_mode(mode: int, persist: bool = true) -> void:
	var target_mode: int = CameraMode.FPS if mode == CameraMode.FPS else CameraMode.ISOMETRIC
	if camera_mode == target_mode:
		_sync_fps_mouse_capture()
		_sync_interior_roof_visibility()
		return
	camera_mode = target_mode
	var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
	if is_fps_mode():
		fps_yaw_rad = wrapf(aim_yaw + PI, -PI, PI) if absf(aim_yaw) > 0.0001 else camera_yaw_rad
		fps_pitch_rad = clampf(fps_pitch_rad, -0.35, 0.25)
		_is_mouse_orbiting = false
		_orbit_mouse_button = 0
		if fps_camera_rig != null:
			fps_camera_rig.rotation = Vector3(fps_pitch_rad, fps_yaw_rad, 0.0)
		if is_local_owner() and not is_headless:
			if fps_camera_3d != null:
				fps_camera_3d.current = true
			if camera_3d != null:
				camera_3d.current = false
		_apply_local_fps_body_visibility(true)
	else:
		camera_yaw_rad = fps_yaw_rad
		_target_camera_yaw = fps_yaw_rad
		if camera_rig != null:
			camera_rig.rotation.y = fps_yaw_rad
		if is_local_owner() and not is_headless:
			if camera_3d != null:
				camera_3d.current = true
			if fps_camera_3d != null:
				fps_camera_3d.current = false
		_apply_local_fps_body_visibility(false)
	_sync_fps_mouse_capture()
	_sync_interior_roof_visibility()
	if persist and is_local_owner() and not is_headless:
		SaveManager.set_setting("camera_mode", "fps" if is_fps_mode() else "isometric", true)


func _sync_interior_roof_visibility() -> void:
	if not is_local_owner() or not is_inside_tree():
		return
	var mw := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if mw != null and mw.map_root != null:
		mw.map_root.set_interior_roof_visible(is_fps_mode())


func toggle_camera_mode(persist: bool = true) -> int:
	var next_mode: int = CameraMode.ISOMETRIC if is_fps_mode() else CameraMode.FPS
	set_camera_mode(next_mode, persist)
	return camera_mode


func set_fps_angles(yaw_rad: float, pitch_rad: float) -> void:
	fps_yaw_rad = wrapf(yaw_rad, -PI, PI)
	fps_pitch_rad = clampf(pitch_rad, FPS_PITCH_MIN_RAD, FPS_PITCH_MAX_RAD)
	if fps_camera_rig != null:
		fps_camera_rig.rotation = Vector3(fps_pitch_rad, fps_yaw_rad, 0.0)


func set_fps_fov(fov_val: float) -> void:
	fps_fov_deg = clampf(fov_val, 70.0, 105.0)
	if fps_camera_3d != null:
		fps_camera_3d.fov = fps_fov_deg


func is_sniper_ads_active() -> bool:
	return is_fps_mode() and active_weapon_index == 3 and is_ads_active and mounted_turret_uid <= 0 and life_state == LifeState.ALIVE


func adjust_sniper_zoom(step: int) -> void:
	var nxt: int = clampi(sniper_zoom_index + step, 0, SNIPER_ZOOM_LEVELS.size() - 1)
	if nxt != sniper_zoom_index:
		sniper_zoom_index = nxt
		if is_local_owner() and not DisplayServer.get_name().to_lower().contains("headless"):
			AudioManager.play_sfx(&"ui_click", 0.02)


func get_sniper_zoom_magnification() -> float:
	return SNIPER_ZOOM_LEVELS[clampi(sniper_zoom_index, 0, SNIPER_ZOOM_LEVELS.size() - 1)]


func get_sniper_zoom_fov_multiplier() -> float:
	return SNIPER_ZOOM_FOV_MULTS[clampi(sniper_zoom_index, 0, SNIPER_ZOOM_FOV_MULTS.size() - 1)]


static func compute_fps_forward_dir(yaw_rad: float, pitch_rad: float) -> Vector3:
	var cp: float = cos(pitch_rad)
	return Vector3(-sin(yaw_rad) * cp, sin(pitch_rad), -cos(yaw_rad) * cp).normalized()


func _setup_fps_camera_rig() -> void:
	if fps_camera_rig != null:
		return
	fps_camera_rig = Node3D.new()
	fps_camera_rig.name = "FPSCameraRig"
	fps_camera_rig.position = Vector3.UP * get_posture_eye_height()
	fps_camera_rig.rotation = Vector3(fps_pitch_rad, fps_yaw_rad, 0.0)
	add_child(fps_camera_rig)

	fps_camera_3d = Camera3D.new()
	fps_camera_3d.name = "FPSCamera3D"
	fps_camera_3d.cull_mask = 0xFFFFF & ~FPSViewmodelBuilder.VIEWMODEL_RENDER_LAYER_BIT
	fps_camera_3d.near = FPS_CAMERA_NEAR
	fps_camera_3d.far = 650.0
	fps_camera_3d.fov = fps_fov_deg
	fps_camera_3d.current = false
	fps_camera_rig.add_child(fps_camera_3d)
	_setup_tactical_flashlight()


func _setup_tactical_flashlight() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _fps_flashlight == null and fps_camera_rig != null:
		_fps_flashlight = SpotLight3D.new()
		_fps_flashlight.name = "TacticalFlashlightFPS"
		_fps_flashlight.position = Vector3(0.14, -0.09, -0.30)
		_fps_flashlight.light_color = Color(0.92, 0.97, 1.0)
		_fps_flashlight.light_energy = 4.8
		_fps_flashlight.spot_range = 36.0
		_fps_flashlight.spot_angle = 32.0
		_fps_flashlight.spot_attenuation = 1.15
		_fps_flashlight.shadow_enabled = false
		_fps_flashlight.visible = false
		fps_camera_rig.add_child(_fps_flashlight)

	if _world_flashlight == null and weapon_rig != null:
		_world_flashlight = SpotLight3D.new()
		_world_flashlight.name = "TacticalFlashlight3P"
		_world_flashlight.position = Vector3(0.0, 0.14, 0.55)
		_world_flashlight.rotation = Vector3(-0.08, PI, 0.0)
		_world_flashlight.light_color = Color(0.92, 0.97, 1.0)
		_world_flashlight.light_energy = 4.2
		_world_flashlight.spot_range = 32.0
		_world_flashlight.spot_angle = 34.0
		_world_flashlight.spot_attenuation = 1.2
		_world_flashlight.shadow_enabled = false
		_world_flashlight.visible = false
		weapon_rig.add_child(_world_flashlight)

		var cone_mesh := CylinderMesh.new()
		cone_mesh.top_radius = 0.05
		cone_mesh.bottom_radius = 1.85
		cone_mesh.height = 7.5
		cone_mesh.radial_segments = 16
		cone_mesh.cap_top = false
		cone_mesh.cap_bottom = false
		var cone_mat := StandardMaterial3D.new()
		cone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cone_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		cone_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		cone_mat.albedo_color = Color(0.78, 0.92, 1.0, 0.065)
		_world_flashlight_cone = MeshInstance3D.new()
		_world_flashlight_cone.name = "FlashlightVolumetricCone"
		_world_flashlight_cone.mesh = cone_mesh
		_world_flashlight_cone.material_override = cone_mat
		_world_flashlight_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_world_flashlight_cone.rotation.x = PI * 0.5
		_world_flashlight_cone.position = Vector3(0.0, 0.0, -3.85)
		_world_flashlight.add_child(_world_flashlight_cone)


func toggle_flashlight() -> void:
	set_flashlight_enabled(not flashlight_enabled)


func set_flashlight_enabled(enabled: bool) -> void:
	if NetworkManager.is_host():
		flashlight_enabled = enabled
		_update_flashlight_visuals()
	else:
		flashlight_enabled = enabled
		_update_flashlight_visuals()
		_request_set_flashlight_rpc.rpc_id(1, enabled)
	AudioManager.play_sfx(&"ui_click", 0.04)


@rpc("any_peer", "call_remote", "reliable")
func _request_set_flashlight_rpc(enabled: bool) -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != peer_id:
		return
	flashlight_enabled = enabled


func get_effective_grenade_element() -> int:
	if grenade_element_mode != WEAPON_ELEM_NONE:
		return clampi(grenade_element_mode, 0, 3)
	return clampi(weapon_element_mode, 0, 3)


func set_grenade_element(elem_mode: int) -> void:
	var clamped: int = clampi(elem_mode, 0, 3)
	if NetworkManager.is_host():
		grenade_element_mode = clamped
	else:
		grenade_element_mode = clamped
		_request_set_grenade_element_rpc.rpc_id(1, clamped)
	AudioManager.play_sfx(&"ui_click", 0.04)


func cycle_grenade_element() -> int:
	var next_e: int = (grenade_element_mode + 1) % 4
	set_grenade_element(next_e)
	return next_e


@rpc("any_peer", "call_remote", "reliable")
func _request_set_grenade_element_rpc(elem_mode: int) -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id != peer_id:
		return
	grenade_element_mode = clampi(elem_mode, 0, 3)


func select_weapon_from_wheel(slot: int) -> void:
	if slot < 0 or slot >= weapon_arsenal.size():
		return
	_select_arsenal_slot(slot)


func _update_flashlight_visuals() -> void:
	if not _flashlight_auto_checked and NetworkManager.is_host():
		var mw := get_tree().get_first_node_in_group(&"match_world")
		if mw != null and mw.get("map_root") != null:
			_flashlight_auto_checked = true
			var mr: Node = mw.get("map_root")
			var enclosed: bool = bool(mr.get("is_enclosed_map")) if mr != null else false
			var mid: StringName = mw.get("selected_map_id") if mw.get("selected_map_id") != null else &""
			var mid_str: String = String(mid).to_lower()
			if enclosed or mid_str.contains("laboratory") or mid_str.contains("bunker") or mid_str.contains("expedition"):
				flashlight_enabled = true
	if _fps_flashlight == null and _world_flashlight == null:
		return
	var alive_on: bool = flashlight_enabled and life_state == LifeState.ALIVE and mounted_turret_uid <= 0
	var local_fps: bool = is_local_owner() and is_fps_mode()
	if _fps_flashlight != null:
		_fps_flashlight.visible = alive_on and local_fps
	if _world_flashlight != null:
		_world_flashlight.visible = alive_on and not local_fps
	if _world_flashlight_cone != null:
		_world_flashlight_cone.visible = alive_on and not local_fps


func _apply_local_fps_body_visibility(hide_for_fps: bool) -> void:
	if not is_local_owner():
		return
	if visual_rig != null:
		var setting: GeometryInstance3D.ShadowCastingSetting = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			if hide_for_fps
			else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		)
		var stack: Array[Node] = [visual_rig]
		while not stack.is_empty():
			var cur: Node = stack.pop_back()
			if cur is GeometryInstance3D:
				(cur as GeometryInstance3D).cast_shadow = setting
			for ch: Node in cur.get_children():
				stack.append(ch)
	if ground_ring != null:
		ground_ring.visible = (life_state != LifeState.DEAD_WAITING_ROUND) and not hide_for_fps
	if status_label != null:
		status_label.visible = not hide_for_fps


func _sync_fps_mouse_capture() -> void:
	if not is_local_owner() or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var sim_active: bool = input_state != null and input_state.is_using_simulated_input()
	var should_capture: bool = (
		is_fps_mode()
		and not InputDeviceManager.is_gameplay_input_blocked()
		and not InputDeviceManager.is_using_gamepad()
		and life_state != LifeState.DEAD_WAITING_ROUND
		and not sim_active
	)
	var desired_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED if should_capture else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != desired_mode:
		Input.mouse_mode = desired_mode


func _unhandled_input(event: InputEvent) -> void:
	if not is_local_owner() or InputDeviceManager.is_gameplay_input_blocked():
		return
	if input_state != null and input_state.is_using_simulated_input():
		return

	if life_state == LifeState.ALIVE:
		if InputMap.has_action(&"toggle_flashlight") and event.is_action_pressed(&"toggle_flashlight", false):
			toggle_flashlight()
			var vp_l := get_viewport()
			if vp_l != null:
				vp_l.set_input_as_handled()
			return
		elif InputMap.has_action(&"cycle_grenade_element") and event.is_action_pressed(&"cycle_grenade_element", false):
			cycle_grenade_element()
			var vp_j := get_viewport()
			if vp_j != null:
				vp_j.set_input_as_handled()
			return

	if is_fps_mode():
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			var mm_fps := event as InputEventMouseMotion
			var ads_sens_mult: float = lerpf(1.0, 0.55, get_ads_blend())
			if is_sniper_ads_active():
				ads_sens_mult *= clampf(_sniper_fov_mult_cur / 0.56, 0.28, 1.0)
			var sens_mult: float = SettingsManager.get_mouse_sensitivity_multiplier() if SettingsManager != null else SaveManager.get_fps_mouse_sensitivity()
			var y_sign: float = -1.0 if (SettingsManager != null and SettingsManager.invert_y) else 1.0
			var sens: float = FPS_MOUSE_BASE_SENS * sens_mult * ads_sens_mult
			set_fps_angles(fps_yaw_rad - mm_fps.relative.x * sens, fps_pitch_rad - mm_fps.relative.y * sens * y_sign)
			if fps_viewmodel_rig != null:
				fps_viewmodel_rig.feed_look_delta(mm_fps.relative.x, mm_fps.relative.y)
		elif event is InputEventMouseButton:
			var mb_fps := event as InputEventMouseButton
			if mb_fps.pressed and not is_build_mode_active and mounted_turret_uid <= 0 and not is_sniper_ads_active():
				if mb_fps.button_index == MOUSE_BUTTON_WHEEL_UP:
					_cycle_weapon(1)
				elif mb_fps.button_index == MOUSE_BUTTON_WHEEL_DOWN:
					_cycle_weapon(-1)
			if mb_fps.button_index == MOUSE_BUTTON_LEFT and mb_fps.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not InputDeviceManager.is_using_gamepad():
				_sync_fps_mouse_capture()
				var vp_fps := get_viewport()
				if vp_fps != null:
					vp_fps.set_input_as_handled()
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
		_update_empty_trigger_audio()
		if _field_scanner != null:
			_field_scanner_left = maxf(0.0, _field_scanner_left - delta)
			_field_scanner.visible = _field_scanner_left > 0.0 and not is_fps_mode() and not is_reloading
			if _field_scanner.visible and camera_3d != null:
				_field_scanner.look_at(camera_3d.global_position, Vector3.UP, true)
	_update_reload_presentation(delta)
	if is_local_owner():
		_update_local_camera(delta)
		if is_fps_mode() and input_state != null and not input_state.is_using_simulated_input() and not InputDeviceManager.is_gameplay_input_blocked():
			input_state.aim_world_pos = _raycast_fps_center_aim()
			assisted_target_world_pos = input_state.aim_world_pos

	_update_visuals(delta)
	_emit_local_state_if_changed()


func present_bioscan(count: int, elite: int, bearing: String, distance: int) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if is_fps_mode() and fps_viewmodel_rig != null:
		fps_viewmodel_rig.present_scanner(count, elite, bearing, distance)
		return
	if _field_scanner == null:
		_field_scanner = HandheldScanner.new()
		var mount: Node3D = _field_scanner_mount if _field_scanner_mount != null else visual_rig
		mount.add_child(_field_scanner)
		if _field_scanner_mount != null:
			var inverse_scale: float = 1.0 / maxf(0.001, mount.global_basis.get_scale().x)
			_field_scanner.scale = Vector3.ONE * inverse_scale
			_field_scanner.position.y = 0.055 * inverse_scale
		else:
			_field_scanner.position = Vector3(0.34, 1.28, 0.41)
	_field_scanner.set_contacts(count, elite, bearing, distance)
	_field_scanner_left = 2.5


func _physics_process(delta: float) -> void:
	if InputDeviceManager.match_loading:
		return
	if not NetworkManager.is_host():
		_update_footstep_audio(delta)
		return

	if life_state != LifeState.ALIVE:
		_audio_last_feet = Vector3.INF
		is_sprinting = false
		_coyote_left = 0.0
		if input_state != null:
			_last_jump_sequence = input_state.jump_sequence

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
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world != null and world.map_root.woods != null and world.map_root.woods.recover_if_outside(self):
		return
	_update_footstep_audio(delta)
	_process_weapon(delta)
	_process_equipments()
	_process_interaction(delta)


func _update_empty_trigger_audio() -> void:
	var pressed: bool = input_state != null and input_state.is_firing and not InputDeviceManager.is_gameplay_input_blocked()
	if pressed and not _empty_trigger_held and ammo_in_mag == 0 and mounted_turret_uid <= 0 and life_state == LifeState.ALIVE:
		AudioManager.play_sfx(&"dry_fire", 0.055)
	_empty_trigger_held = pressed


func _update_footstep_audio(delta: float) -> void:
	if AudioManager._is_headless():
		return
	if life_state != LifeState.ALIVE or mounted_turret_uid > 0:
		_audio_last_feet = Vector3.INF
		return
	var position_now: Vector3 = global_position
	var has_previous: bool = _audio_last_feet.is_finite()
	var displacement: Vector3 = position_now - _audio_last_feet if has_previous else Vector3.ZERO
	_audio_last_feet = position_now
	_audio_step_cooldown = maxf(0.0, _audio_step_cooldown - delta)
	if has_previous and displacement.length_squared() < 0.000004 and _audio_grounded:
		_audio_quiet_time += delta
		if _audio_quiet_time > 0.23:
			_audio_step_distance = 0.0
		return
	_audio_quiet_time = 0.0
	if displacement.length_squared() > 3.25:
		has_previous = false
	var floor_hit: Dictionary = SurfaceAudio.raycast_ground(
		get_world_3d().direct_space_state, position_now + Vector3.UP * 0.20, position_now + Vector3.DOWN * 0.18
	)
	var grounded_now: bool = not floor_hit.is_empty() and (floor_hit["normal"] as Vector3).y > 0.58
	if grounded_now:
		var floor_pos: Vector3 = floor_hit["position"]
		_audio_surface = SurfaceAudio.material_at(floor_hit.get("collider") as Node, floor_pos)
	if not has_previous:
		_audio_grounded = grounded_now
		_audio_step_distance = 0.0
		return

	var accent_db: float = 0.0
	if _audio_grounded != grounded_now:
		_audio_grounded = grounded_now
		_audio_step_distance = 0.0
		if not grounded_now and displacement.y <= 0.035:
			return
		accent_db = 2.5 if grounded_now else -4.0
	elif grounded_now and not is_dashing:
		var distance: float = Vector2(displacement.x, displacement.z).length()
		var spacing: float = SurfaceAudio.step_spacing(is_sprinting, is_crouched)
		_audio_step_distance = minf(_audio_step_distance + distance, spacing * 1.5)
		if _audio_step_distance < spacing or _audio_step_cooldown > 0.0:
			return
		_audio_step_distance -= spacing
		accent_db = -6.0 if is_crouched else (2.0 if is_sprinting else 0.0)
	else:
		return
	_audio_step_cooldown = 0.20
	AudioManager.play_player_foley(SurfaceAudio.footstep_id(_audio_surface, _audio_step_variant), position_now, is_local_owner(), accent_db)
	_audio_step_variant = (_audio_step_variant + 1) % 3


static func rotate_input_by_camera_yaw(screen_vec: Vector2, cam_yaw: float) -> Vector2:
	if absf(cam_yaw) < 0.0001 or screen_vec.length_squared() < 0.00001:
		return screen_vec
	var c: float = cos(cam_yaw)
	var s: float = sin(cam_yaw)
	return Vector2(screen_vec.x * c + screen_vec.y * s, -screen_vec.x * s + screen_vec.y * c)


func _sample_local_input() -> void:
	_sync_fps_mouse_capture()
	if input_state == null or input_state.is_using_simulated_input():
		return
	if InputDeviceManager.is_gameplay_input_blocked():
		input_state.move_input = Vector2.ZERO
		input_state.is_firing = false
		input_state.reload_pressed = false
		input_state.dash_pressed = false
		input_state.sprint_pressed = false
		input_state.crouch_pressed = false
		_pad_sprint = false
		_pad_l3_held = Input.is_action_pressed("sprint")
		_pad_r3_held = Input.is_action_pressed("crouch")
		_pad_interact_time = 0.0
		input_state.interact_held = false
		input_state.equip_1_pressed = false
		input_state.equip_2_pressed = false
		is_aim_assist_active = false
		_is_mouse_orbiting = false
		_orbit_mouse_button = 0
		return

	var using_pad: bool = InputDeviceManager.is_using_gamepad()
	var pad_view_held: bool = using_pad and Input.is_action_pressed("scoreboard")
	if Input.is_action_just_pressed("toggle_camera_mode") or (pad_view_held and Input.is_action_just_pressed("sprint")):
		toggle_camera_mode(true)

	var cam_yaw: float = fps_yaw_rad if is_fps_mode() else (camera_rig.rotation.y if camera_rig != null else 0.0)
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

	var cam_dt: float = get_process_delta_time()
	if _post_build_fire_lock > 0.0:
		_post_build_fire_lock = maxf(0.0, _post_build_fire_lock - cam_dt)
	input_state.is_firing = Input.is_action_pressed("fire") and not is_build_mode_active and _post_build_fire_lock <= 0.0
	input_state.reload_pressed = not pad_view_held and Input.is_action_pressed("reload")
	_sample_mobility_and_weapons(using_pad, pad_view_held)
	var interacting: bool = not pad_view_held and Input.is_action_pressed("interact")
	_pad_interact_time = _pad_interact_time + cam_dt if interacting else 0.0
	input_state.interact_held = interacting and (not using_pad or _pad_interact_time >= PAD_INTERACT_HOLD)
	var item_one: bool = Input.is_action_pressed("equip_slot_1")
	var item_two: bool = Input.is_action_pressed("equip_slot_2")
	var equipment_chord: bool = using_pad and item_one and item_two
	input_state.equip_1_pressed = item_one and not pad_view_held and not equipment_chord
	input_state.equip_2_pressed = item_two and not pad_view_held and not equipment_chord
	input_state.is_fps_aim = is_fps_mode()
	input_state.aim_at_enemy = false
	is_ads_active = is_fps_mode() and not pad_view_held and Input.is_action_pressed("aim_down_sights") and not is_build_mode_active and not is_reloading and mounted_turret_uid <= 0 and life_state == LifeState.ALIVE
	input_state.is_ads = is_ads_active

	if not is_fps_mode():
		if InputDeviceManager.is_using_gamepad():
			if pad_view_held and not Input.is_action_pressed("aim_down_sights"):
				if Input.is_action_just_pressed("structure_slot_1"):
					adjust_camera_zoom(-0.12)
				elif Input.is_action_just_pressed("structure_slot_3"):
					adjust_camera_zoom(0.12)
				if Input.is_action_pressed("structure_slot_4"):
					adjust_camera_yaw(CAMERA_KEY_ROTATE_SPEED * cam_dt)
				elif Input.is_action_pressed("structure_slot_2"):
					adjust_camera_yaw(-CAMERA_KEY_ROTATE_SPEED * cam_dt)
				if Input.is_action_just_pressed("crouch"):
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

	if is_fps_mode():
		if is_sniper_ads_active():
			if InputDeviceManager.is_using_gamepad():
				if not pad_view_held:
					if Input.is_action_just_pressed("structure_slot_1"):
						adjust_sniper_zoom(1)
					elif Input.is_action_just_pressed("structure_slot_3"):
						adjust_sniper_zoom(-1)
			else:
				if Input.is_action_just_pressed("camera_zoom_in"):
					adjust_sniper_zoom(1)
				elif Input.is_action_just_pressed("camera_zoom_out"):
					adjust_sniper_zoom(-1)
		if InputDeviceManager.is_using_gamepad():
			var raw_fps_aim := Vector2(
				Input.get_joy_axis(InputDeviceManager.active_joypad_device, JOY_AXIS_RIGHT_X),
				Input.get_joy_axis(InputDeviceManager.active_joypad_device, JOY_AXIS_RIGHT_Y)
			)
			_apply_fps_gamepad_look_and_assist(cam_dt, raw_fps_aim)
		else:
			is_aim_assist_active = false
		return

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
		if is_aim_assist_active:
			input_state.aim_world_pos.y = float(assist_res.get("target_y", global_position.y + 0.75))
			input_state.aim_at_enemy = true
		assisted_target_world_pos = input_state.aim_world_pos
	else:
		is_aim_assist_active = false
		input_state.aim_world_pos = _raycast_mouse_to_ground()


func _sample_mobility_and_weapons(using_pad: bool, view_held: bool) -> void:
	var can_move: bool = life_state == LifeState.ALIVE and not is_build_mode_active and mounted_turret_uid <= 0
	var left: bool = Input.is_action_pressed("sprint")
	var right: bool = Input.is_action_pressed("crouch")
	var dash_chord: bool = using_pad and left and right
	var click: bool = using_pad and left and not _pad_l3_held
	var crouch_click: bool = using_pad and right and not _pad_r3_held
	_pad_l3_held = using_pad and left
	_pad_r3_held = using_pad and right
	var field_input: bool = can_move and not view_held
	input_state.dash_pressed = field_input and (Input.is_action_pressed("dash") or (dash_chord and (click or crouch_click)))
	input_state.crouch_pressed = field_input and right and not dash_chord
	input_state.jump_held = field_input and Input.is_action_pressed("jump")
	input_state.swim_look_pitch = fps_pitch_rad if is_fps_mode() else 0.0
	if field_input and Input.is_action_just_pressed("jump"):
		input_state.jump_sequence += 1

	if using_pad:
		var can_sprint: bool = (
			field_input and not right and not input_state.dash_pressed and stamina > 0.0
			and input_state.move_input.length_squared() > 0.04
		)
		if not can_sprint:
			_pad_sprint = false
		elif click:
			_pad_sprint = not _pad_sprint
		input_state.sprint_pressed = _pad_sprint
		if can_move and view_held:
			_sample_pad_arsenal()
		return

	_pad_sprint = false
	input_state.sprint_pressed = field_input and left
	if not field_input:
		return
	for index: int in range(mini(weapon_arsenal.size(), WEAPON_SLOT_ACTIONS.size())):
		if Input.is_action_just_pressed(WEAPON_SLOT_ACTIONS[index]):
			_select_arsenal_slot(index)
			return
	if Input.is_action_just_pressed("weapon_next"):
		_cycle_weapon(1)
	elif Input.is_action_just_pressed("weapon_prev"):
		_cycle_weapon(-1)


func _sample_pad_arsenal() -> void:
	if Input.is_action_pressed("aim_down_sights"):
		for index: int in range(mini(weapon_arsenal.size(), WEAPON_SLOT_ACTIONS.size())):
			if Input.is_action_just_pressed("structure_slot_%d" % (index + 1)):
				_select_arsenal_slot(index)
				return
	elif Input.is_action_just_pressed("equip_slot_1"):
		_cycle_weapon(-1)
	elif Input.is_action_just_pressed("equip_slot_2"):
		_cycle_weapon(1)


func _select_arsenal_slot(index: int) -> void:
	if is_weapon_unlocked(index):
		input_state.selected_weapon_index = index
	else:
		var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
		if world != null:
			world.request_unlock_weapon(index)


func _cycle_weapon(offset: int) -> void:
	if input_state == null or weapon_arsenal.is_empty() or life_state != LifeState.ALIVE:
		return
	var unlocked: Array[int] = get_unlocked_weapon_indices()
	if unlocked.size() <= 1:
		if not unlocked.is_empty():
			input_state.selected_weapon_index = unlocked[0]
		return
	var cur_pos: int = unlocked.find(input_state.selected_weapon_index)
	if cur_pos == -1:
		cur_pos = unlocked.find(active_weapon_index)
	if cur_pos == -1:
		input_state.selected_weapon_index = unlocked[0]
		return
	input_state.selected_weapon_index = unlocked[posmod(cur_pos + offset, unlocked.size())]


func is_weapon_unlocked(idx: int) -> bool:
	return idx >= 0 and idx < weapon_arsenal.size() and (unlocked_weapon_mask & (1 << idx)) != 0


func get_unlocked_weapon_indices() -> Array[int]:
	var result: Array[int] = []
	for i: int in range(weapon_arsenal.size()):
		if is_weapon_unlocked(i):
			result.append(i)
	return result


func get_unlocked_weapon_count() -> int:
	var count: int = 0
	for i: int in range(weapon_arsenal.size()):
		if is_weapon_unlocked(i):
			count += 1
	return count


func can_unlock_weapon(idx: int) -> bool:
	return idx >= 0 and idx < weapon_arsenal.size() and not is_weapon_unlocked(idx) and get_unlocked_weapon_count() < MAX_EQUIPPED_WEAPONS


func set_initial_loadout(primary_idx: int) -> void:
	var idx: int = clampi(primary_idx, 0, maxi(0, weapon_arsenal.size() - 1))
	unlocked_weapon_mask = (1 << idx)
	if active_weapon_index >= 0 and active_weapon_index < _weapon_mags.size():
		_weapon_mags[active_weapon_index] = ammo_in_mag
	_cancel_weapon_reload()
	active_weapon_index = idx
	if input_state != null:
		input_state.selected_weapon_index = idx
	_sync_active_weapon_ammo()
	_refresh_weapon_mesh()


func unlock_weapon_server(idx: int) -> bool:
	if not can_unlock_weapon(idx):
		return false
	unlocked_weapon_mask |= (1 << idx)
	if active_weapon_index >= 0 and active_weapon_index < _weapon_mags.size():
		_weapon_mags[active_weapon_index] = ammo_in_mag
	_cancel_weapon_reload()
	active_weapon_index = idx
	if input_state != null:
		input_state.selected_weapon_index = idx
	_fire_cooldown = 0.12
	_sync_active_weapon_ammo()
	_refresh_weapon_mesh()
	return true


func unlock_all_weapons_for_test() -> void:
	unlocked_weapon_mask = 15


func get_weapon_intrinsic_element(weapon_idx: int) -> int:
	var slot: int = clampi(weapon_idx, 0, 4)
	return (weapon_element_packed >> (slot * 2)) & 3


func set_weapon_intrinsic_element_server(weapon_idx: int, elem_mode: int) -> void:
	var slot: int = clampi(weapon_idx, 0, 4)
	var elem: int = clampi(elem_mode, 0, 3)
	var clear_mask: int = ~(3 << (slot * 2))
	weapon_element_packed = (weapon_element_packed & clear_mask) | (elem << (slot * 2))
	if active_weapon_index == slot:
		weapon_element_mode = elem if elem != WEAPON_ELEM_NONE else weapon_element_mode
		_apply_weapon_visual_evolution(true)


func set_pistol_start_loadout() -> void:
	weapon_element_packed = 0
	weapon_element_mode = WEAPON_ELEM_NONE
	set_initial_loadout(WEAPON_PISTOL_INDEX)


func grant_elemental_weapon_server(weapon_idx: int, elem_mode: int) -> bool:
	var idx: int = clampi(weapon_idx, 0, 3)
	var elem: int = clampi(elem_mode, WEAPON_ELEM_BURN, WEAPON_ELEM_CRYO)
	var pistol_bit: int = 1 << WEAPON_PISTOL_INDEX
	if (unlocked_weapon_mask & (1 << idx)) == 0:
		if get_unlocked_weapon_count() >= MAX_EQUIPPED_WEAPONS and (unlocked_weapon_mask & pistol_bit) != 0:
			# Apos conquistar 2 armas principais, aposenta a pistola inicial mantendo 2/2 no arsenal
			unlocked_weapon_mask &= ~pistol_bit
		elif get_unlocked_weapon_count() >= MAX_EQUIPPED_WEAPONS:
			# Substitui a arma ativa atual se o jogador ja possuir 2 armas principais
			unlocked_weapon_mask &= ~(1 << active_weapon_index)
		unlocked_weapon_mask |= (1 << idx)
	set_weapon_intrinsic_element_server(idx, elem)
	weapon_visual_tier = maxi(weapon_visual_tier, 1)
	if active_weapon_index >= 0 and active_weapon_index < _weapon_mags.size():
		_weapon_mags[active_weapon_index] = ammo_in_mag
	_cancel_weapon_reload()
	active_weapon_index = idx
	if input_state != null:
		input_state.selected_weapon_index = idx
	_fire_cooldown = 0.12
	_sync_active_weapon_ammo()
	_refresh_weapon_mesh()
	refresh_roguelike_stats()
	return true


func get_marksman_damage_multiplier() -> float:
	return 1.0 + float(clampi(marksman_streak, 0, MARKSMAN_MAX_STACKS)) * MARKSMAN_DAMAGE_PER_STACK


func register_marksman_action_server(is_kill: bool, is_critical: bool) -> Dictionary:
	if not NetworkManager.is_host() or life_state != LifeState.ALIVE:
		return {"streak": marksman_streak, "bonus_scrap": 0, "ammo_refunded": false, "tier_up": false}
	var previous_streak: int = marksman_streak
	if is_kill or is_critical:
		var gain: int = 2 if (is_kill and is_critical) else 1
		marksman_streak = clampi(marksman_streak + gain, 0, MARKSMAN_MAX_STACKS)
		marksman_timer = MARKSMAN_DECAY_WINDOW
	var bonus_scrap: int = 0
	var ammo_refunded: bool = false
	if is_kill:
		var refund: float = MARKSMAN_CRIT_COOLDOWN_REFUND if is_critical else MARKSMAN_KILL_COOLDOWN_REFUND
		dash_cooldown_left = maxf(0.0, dash_cooldown_left - refund)
		equip_1_cooldown_left = maxf(0.0, equip_1_cooldown_left - refund)
		equip_2_cooldown_left = maxf(0.0, equip_2_cooldown_left - refund)
		if is_critical:
			bonus_scrap = MARKSMAN_CRIT_SCRAP_BONUS
			if not is_reloading and ammo_in_mag < max_ammo:
				ammo_in_mag = mini(max_ammo, ammo_in_mag + 1)
				if active_weapon_index >= 0 and active_weapon_index < _weapon_mags.size():
					_weapon_mags[active_weapon_index] = ammo_in_mag
				ammo_refunded = true
		elif marksman_streak >= 4:
			bonus_scrap = 2
	return {
		"streak": marksman_streak,
		"bonus_scrap": bonus_scrap,
		"ammo_refunded": ammo_refunded,
		"tier_up": (previous_streak < 4 and marksman_streak >= 4) or (previous_streak < 8 and marksman_streak >= 8),
	}


func get_posture_eye_height() -> float:
	if life_state == LifeState.DOWNED:
		return 0.65
	return CROUCH_EYE_HEIGHT if is_crouched else FPS_EYE_HEIGHT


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

	var best_enemy: EnemyBase = null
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
	return {"dir": assisted_dir, "assisted": true, "target_dist": best_dist, "target_y": best_enemy.get_shot_body_center().y}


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


func _get_gunner_eye_origin(turret: DefenseStructure) -> Vector3:
	var horizontal_forward := Vector3(-sin(fps_yaw_rad), 0.0, -cos(fps_yaw_rad))
	# A torre criogênica tem um emissor central alto, com órbitas que passam à frente da lente.
	var camera_offset: float = 1.05 if turret is FreezeTurret else -0.35
	return turret.global_position + Vector3.UP * turret.get_gunner_eye_height() + horizontal_forward * camera_offset


func _get_fps_eye_origin() -> Vector3:
	if is_local_owner() and fps_camera_3d != null and not DisplayServer.get_name().to_lower().contains("headless"):
		return fps_camera_3d.global_position
	var mounted: DefenseStructure = get_mounted_turret()
	if mounted != null:
		return _get_gunner_eye_origin(mounted)
	return global_position + Vector3.UP * get_posture_eye_height()


func _raycast_fps_center_aim() -> Vector3:
	var mounted_t: DefenseStructure = get_mounted_turret()
	var eye_origin: Vector3 = _get_fps_eye_origin()
	var excludes: Array[RID] = [get_rid()]
	if mounted_t != null:
		excludes.append(mounted_t.get_rid())
	var fwd_dir: Vector3 = compute_fps_forward_dir(fps_yaw_rad, fps_pitch_rad)
	if is_inside_tree():
		var w3d := get_world_3d()
		if w3d != null and w3d.direct_space_state != null:
			var q := PhysicsRayQueryParameters3D.create(eye_origin, eye_origin + fwd_dir * 180.0, 1 | 2 | EnemyBase.HITBOX_LAYER)
			q.collide_with_areas = true
			q.collide_with_bodies = true
			q.exclude = excludes
			var hit_3d: Dictionary = w3d.direct_space_state.intersect_ray(q)
			if not hit_3d.is_empty():
				return hit_3d["position"] as Vector3
	return eye_origin + fwd_dir * 180.0


func _apply_fps_gamepad_look_and_assist(delta: float, raw_aim: Vector2) -> void:
	var dz: float = SaveManager.get_gamepad_deadzone()
	var aim_sens: float = SaveManager.get_fps_gamepad_sensitivity()
	var mag: float = raw_aim.length()
	var look_vec := Vector2.ZERO
	if mag > dz:
		var scaled: float = clampf((mag - dz) / maxf(0.05, 1.0 - dz), 0.0, 1.0)
		look_vec = (raw_aim / mag) * pow(scaled, 1.6)

	var eye_origin: Vector3 = global_position + Vector3.UP * get_posture_eye_height()
	var mounted: DefenseStructure = get_mounted_turret()
	if mounted != null:
		eye_origin = _get_gunner_eye_origin(mounted)
	var cur_fwd: Vector3 = compute_fps_forward_dir(fps_yaw_rad, fps_pitch_rad)
	var best_enemy: EnemyBase = null
	var best_score: float = -1.0
	var best_target_pos := Vector3.ZERO
	var assist_on: bool = SaveManager.is_aim_assist_enabled()
	var assist_str: float = SaveManager.get_aim_assist_strength()

	if assist_on and assist_str > 0.01 and not is_build_mode_active and is_inside_tree():
		var tree := get_tree()
		if tree != null:
			for node: Node in tree.get_nodes_in_group(&"enemies"):
				var e := node as EnemyBase
				if e == null or not is_instance_valid(e) or e.health <= 0.0:
					continue
				var t_pos: Vector3 = e.get_shot_body_center()
				var to_e: Vector3 = t_pos - eye_origin
				var dist: float = to_e.length()
				if dist < 0.8 or dist > AIM_ASSIST_MAX_RANGE:
					continue
				var e_dir: Vector3 = to_e / dist
				var ang: float = acos(clampf(cur_fwd.dot(e_dir), -1.0, 1.0))
				if ang > FPS_AIM_ASSIST_CONE_RAD:
					continue
				if not _has_aim_line_of_sight(e):
					continue
				var sc: float = (1.0 - ang / FPS_AIM_ASSIST_CONE_RAD) * 0.80 + (1.0 - dist / AIM_ASSIST_MAX_RANGE) * 0.20
				if sc > best_score:
					best_score = sc
					best_enemy = e
					best_target_pos = t_pos

	is_aim_assist_active = (best_enemy != null)
	var slowdown: float = lerpf(1.0, 0.45, assist_str) if best_enemy != null else 1.0
	var ads_pad_mult: float = lerpf(1.0, 0.55, get_ads_blend())
	if is_sniper_ads_active():
		ads_pad_mult *= clampf(_sniper_fov_mult_cur / 0.56, 0.28, 1.0)
	var y_sign_pad: float = -1.0 if (SettingsManager != null and SettingsManager.invert_y) else 1.0
	var next_yaw: float = fps_yaw_rad - look_vec.x * FPS_GAMEPAD_YAW_SPEED * aim_sens * slowdown * ads_pad_mult * delta
	var next_pitch: float = fps_pitch_rad - look_vec.y * y_sign_pad * FPS_GAMEPAD_PITCH_SPEED * aim_sens * slowdown * ads_pad_mult * delta
	if fps_viewmodel_rig != null and look_vec.length_squared() > 0.001:
		fps_viewmodel_rig.feed_look_delta(look_vec.x * 16.0, look_vec.y * 16.0)

	if best_enemy != null and (look_vec.length_squared() > 0.002 or (input_state != null and input_state.is_firing)):
		var to_best: Vector3 = (best_target_pos - eye_origin).normalized()
		var dst_yaw: float = atan2(-to_best.x, -to_best.z)
		var dst_pitch: float = asin(clampf(to_best.y, -0.98, 0.98))
		var pull_rate: float = clampf(delta * 4.5 * assist_str, 0.0, 0.35)
		next_yaw = lerp_angle(next_yaw, dst_yaw, pull_rate)
		next_pitch = lerpf(next_pitch, dst_pitch, pull_rate)

	set_fps_angles(next_yaw, next_pitch)


func _raycast_mouse_to_ground() -> Vector3:
	if camera_3d == null or not is_inside_tree():
		return global_position + Vector3.FORWARD * 6.0
	var vp: Viewport = get_viewport()
	if vp == null:
		return global_position + Vector3.FORWARD * 6.0
	input_state.aim_at_enemy = false
	var mouse_pos: Vector2 = vp.get_mouse_position()
	var ray_origin: Vector3 = camera_3d.project_ray_origin(mouse_pos)
	var ray_dir: Vector3 = camera_3d.project_ray_normal(mouse_pos)
	var w3d := get_world_3d()
	if w3d != null and w3d.direct_space_state != null:
		var q := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 160.0, 1 | 2 | EnemyBase.HITBOX_LAYER)
		q.collide_with_areas = true
		q.collide_with_bodies = true
		var hit_3d: Dictionary = w3d.direct_space_state.intersect_ray(q)
		if not hit_3d.is_empty():
			input_state.aim_at_enemy = hit_3d.get("collider") is Area3D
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

	if fps_camera_rig != null:
		var mounted_t: DefenseStructure = get_mounted_turret()
		if is_fps_mode() and mounted_t != null and life_state == LifeState.ALIVE:
			fps_camera_rig.global_position = _get_gunner_eye_origin(mounted_t)
		else:
			var current_eye: float = fps_camera_rig.position.y
			fps_camera_rig.position = Vector3.UP * lerpf(current_eye, get_posture_eye_height(), clampf(delta * 17.0, 0.0, 1.0))
		fps_camera_rig.rotation = Vector3(fps_pitch_rad, fps_yaw_rad, 0.0)
	if fps_camera_3d != null:
		var comfort_bob: bool = SaveManager.is_fps_head_bob_enabled()
		var dash_fov_amp: float = 7.5 if comfort_bob else 3.0
		var want_dash_fov: float = dash_fov_amp if (is_dashing or _dash_timer > 0.0) else 0.0
		_dash_fov_boost = lerpf(_dash_fov_boost, want_dash_fov, minf(1.0, maxf(delta, 0.016) * 14.0))
		var want_sprint_fov: float = (4.4 if comfort_bob else 2.0) if is_sprinting else 0.0
		_sprint_fov_boost = lerpf(_sprint_fov_boost, want_sprint_fov, clampf(delta * 9.0, 0.0, 1.0))
		var ads_b: float = get_ads_blend()
		_sniper_fov_mult_cur = lerpf(_sniper_fov_mult_cur, get_sniper_zoom_fov_multiplier(), minf(1.0, maxf(delta, 0.016) * 14.0))
		var ads_mult: float = _sniper_fov_mult_cur if active_weapon_index == 3 else (fps_viewmodel_rig.get_ads_fov_multiplier(active_weapon_index) if fps_viewmodel_rig != null else 0.78)
		fps_camera_3d.fov = (fps_fov_deg + _dash_fov_boost + _sprint_fov_boost) * lerpf(1.0, ads_mult, ads_b)
		if _camera_trauma > 0.001:
			var shake_amp: float = 0.14 if comfort_bob else 0.06
			var fps_shake: float = _camera_trauma * _camera_trauma * shake_amp
			fps_camera_3d.position = Vector3(
				randf_range(-fps_shake, fps_shake),
				randf_range(-fps_shake, fps_shake),
				0.0
			)
		else:
			fps_camera_3d.position = Vector3.ZERO
	if is_local_owner() and not DisplayServer.get_name().to_lower().contains("headless") and is_fps_mode():
		var use_spec_cam: bool = (life_state == LifeState.DEAD_WAITING_ROUND)
		if fps_camera_3d != null:
			fps_camera_3d.current = not use_spec_cam
		if camera_3d != null:
			camera_3d.current = use_spec_cam
	if fps_viewmodel_rig != null and is_local_owner():
		var vm_vis: bool = is_fps_mode() and life_state == LifeState.ALIVE and mounted_turret_uid <= 0
		fps_viewmodel_rig.set_visible_fps(vm_vis)
		fps_viewmodel_rig.set_swim_lowered(is_swimming)
		fps_viewmodel_rig.set_ads_state(is_ads_active and not is_swimming)
		fps_viewmodel_rig.update_rig(
			delta,
			fps_camera_3d,
			_smoothed_move_vel,
			fps_yaw_rad,
			is_on_floor(),
			_reload_visual_duration > 0.0,
			is_dashing or _dash_timer > 0.0,
			active_weapon_index,
			_reload_visual_progress
		)
	if is_local_owner():
		_update_camera_underwater_state()


func _get_spectator_target_position() -> Vector3:
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("get_spectator_focus_position"):
		return match_world.call("get_spectator_focus_position")
	return Vector3.ZERO


func _process_timers(delta: float) -> void:
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_shot_recoil *= exp(-delta * FPSViewmodelRig.WEAPON_RECOVERY[active_weapon_index])
	dash_cooldown_left = maxf(0.0, dash_cooldown_left - delta)
	equip_1_cooldown_left = maxf(0.0, equip_1_cooldown_left - delta)
	equip_2_cooldown_left = maxf(0.0, equip_2_cooldown_left - delta)
	if marksman_timer > 0.0:
		marksman_timer = maxf(0.0, marksman_timer - delta)
		if marksman_timer <= 0.0:
			marksman_streak = 0
	if life_state != LifeState.ALIVE and marksman_streak > 0:
		marksman_streak = 0
		marksman_timer = 0.0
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
	var jump_requested: bool = input_state.jump_sequence != _last_jump_sequence
	_last_jump_sequence = input_state.jump_sequence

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
				_recover_stamina(delta)
				_coyote_left = 0.0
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

	_update_water_state_server(delta)

	if is_swimming:
		# Nado livre em 3D (água funda >= 1.12m): gravidade desativada, flutuabilidade suave + arrasto fluido
		is_crouched = false
		is_dashing = false
		_dash_timer = 0.0
		var swim_spd: float = SWIM_SPEED * (SWIM_SPRINT_MULT if input_state.sprint_pressed else 1.0)
		var swim_dir := move_vec
		var vert_cmd: float = 0.0
		if input_state.is_fps_aim and move_vec.length_squared() > 0.01:
			# Olhar para baixo + frente mergulha; olhar para cima + frente sobe
			var forward_xz := Vector3(-sin(aim_yaw), 0.0, -cos(aim_yaw))
			if absf(forward_xz.dot(move_vec.normalized())) > 0.25:
				var pitch_sin: float = clampf(sin(input_state.swim_look_pitch), -0.85, 0.85)
				vert_cmd += pitch_sin * move_vec.length()
		if input_state.jump_held:
			vert_cmd += 1.0
		if input_state.crouch_pressed:
			vert_cmd -= 1.0

		var target_swim_vel := Vector3(swim_dir.x * swim_spd, clampf(vert_cmd, -1.0, 1.0) * SWIM_VERTICAL_SPEED, swim_dir.z * swim_spd)
		# Flutuabilidade bem suave em repouso (permite explorar o fundo mergulhado sem empurrar rápido para cima)
		var depth_now: float = water_surface_y - global_position.y
		if absf(vert_cmd) < 0.05 and depth_now > WATER_SWIM_DEPTH + 0.12 and not is_submerged:
			target_swim_vel.y += SWIM_BUOYANCY * 0.45
		if depth_now < WATER_SWIM_DEPTH + 0.06 and target_swim_vel.y > 0.0:
			target_swim_vel.y = 0.0

		# Impulso vertical na superfície próximo a bordas/rampas para saída rápida da água
		if jump_requested and depth_now <= WATER_SWIM_DEPTH + 0.45 and (is_on_wall() or is_on_floor() or move_vec.length_squared() > 0.05):
			velocity.y = SWIM_SURFACE_LEDGE_JUMP
			velocity.x = lerpf(velocity.x, move_vec.x * swim_spd * 1.15, 0.65)
			velocity.z = lerpf(velocity.z, move_vec.z * swim_spd * 1.15, 0.65)
		else:
			var drag_rate: float = SWIM_DRAG * (2.6 if target_swim_vel.length_squared() > 0.04 else 1.4)
			velocity = velocity.move_toward(target_swim_vel, drag_rate * delta * 3.2)

		_recover_stamina(delta)
		move_and_slide()
		var swim_min_y: float = _get_map_min_floor_y()
		if global_position.y < swim_min_y:
			global_position.y = swim_min_y

		var to_aim_sw: Vector3 = input_state.aim_world_pos - global_position
		to_aim_sw.y = 0.0
		if to_aim_sw.length_squared() > 0.02:
			aim_yaw = atan2(to_aim_sw.x, to_aim_sw.z)
		return

	if input_state.crouch_pressed and _dash_timer <= 0.0:
		is_crouched = true
	elif is_crouched and _has_headroom_to_stand():
		is_crouched = false

	if dash_just_pressed and not is_crouched and dash_cooldown_left <= 0.0 and _dash_timer <= 0.0:
		_dash_timer = DASH_DURATION
		dash_cooldown_left = maxf(0.45, _get_roguelike_stat(&"player", &"dash_cd_mult", DASH_COOLDOWN) * map_dash_mult)
		if move_vec.length_squared() > 0.01:
			_dash_dir = move_vec.normalized()
		else:
			_dash_dir = Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
		_trigger_dash_fx_rpc.rpc(_dash_dir)

	var shallow_mult: float = WATER_SHALLOW_SPEED_MULT if (is_in_water and not is_swimming) else 1.0
	var eff_speed: float = _get_roguelike_stat(&"player", &"move_speed_mult", MOVE_SPEED) * map_speed_mult * _hazard_move_mult * shallow_mult
	is_dashing = _dash_timer > 0.0
	var grounded: bool = is_on_floor()
	_coyote_left = JUMP_COYOTE if grounded else maxf(_coyote_left - delta, 0.0)
	var apply_jump: bool = jump_requested and _coyote_left > 0.0 and not is_crouched and not is_dashing
	var can_sprint: bool = grounded and not apply_jump and not is_crouched and not is_dashing and not input_state.is_ads
	if can_sprint and input_state.sprint_pressed and move_vec.length_squared() > 0.04 and not _sprint_exhausted:
		stamina = maxf(stamina - SPRINT_DRAIN * delta, 0.0)
		is_sprinting = stamina > 0.0
		_sprint_exhausted = not is_sprinting
		_stamina_regen_delay = 0.48 if is_sprinting else 1.05
	else:
		_recover_stamina(delta)
	if is_sprinting:
		eff_speed *= SPRINT_SPEED_MULT
	elif is_crouched:
		eff_speed *= CROUCH_SPEED_MULT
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

	if apply_jump:
		_coyote_left = 0.0
		velocity.y = JUMP_SPEED
	elif not grounded:
		velocity.y = maxf(velocity.y - 28.0 * delta, -24.0)
	else:
		velocity.y = -0.5
	move_and_slide()
	var floor_min_y: float = _get_map_min_floor_y()
	if global_position.y < floor_min_y:
		global_position.y = floor_min_y

	var to_aim: Vector3 = input_state.aim_world_pos - global_position
	to_aim.y = 0.0
	if to_aim.length_squared() > 0.02:
		aim_yaw = atan2(to_aim.x, to_aim.z)


func _recover_stamina(delta: float) -> void:
	is_sprinting = false
	_stamina_regen_delay = maxf(0.0, _stamina_regen_delay - delta)
	if _stamina_regen_delay == 0.0:
		stamina = minf(MAX_STAMINA, stamina + STAMINA_REGEN * delta)
		if stamina >= SPRINT_RESERVE:
			_sprint_exhausted = false


func _apply_posture_capsule() -> void:
	if _body_collision == null or _standing_capsule == null:
		return
	_body_collision.shape = _crouch_capsule if is_crouched else _standing_capsule
	var height_delta: float = _standing_capsule.height - _crouch_capsule.height
	_body_collision.position.y = _standing_capsule_y - height_delta * 0.5 if is_crouched else _standing_capsule_y


func _has_headroom_to_stand() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _standing_capsule
	query.transform = global_transform * Transform3D(Basis.IDENTITY, Vector3.UP * (_standing_capsule_y + 0.025))
	query.collision_mask = collision_mask
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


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

	if is_local_owner() and not is_weapon_unlocked(input_state.selected_weapon_index) and is_weapon_unlocked(active_weapon_index):
		input_state.selected_weapon_index = active_weapon_index

	var requested_idx: int = clampi(input_state.selected_weapon_index, 0, weapon_arsenal.size() - 1)
	if requested_idx != active_weapon_index and is_weapon_unlocked(requested_idx):
		if active_weapon_index < _weapon_mags.size():
			_weapon_mags[active_weapon_index] = ammo_in_mag
		_cancel_weapon_reload()
		active_weapon_index = requested_idx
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

	if is_reloading or is_swimming:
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
	var eff_mag: int = maxi(1, roundi(_get_roguelike_stat(&"weapon", &"mag_size_mult", float(w_data.magazine_size))))
	max_ammo = eff_mag
	if active_weapon_index < _weapon_mags.size():
		ammo_in_mag = mini(_weapon_mags[active_weapon_index], max_ammo)
	else:
		ammo_in_mag = max_ammo


func _start_reload(w_data: WeaponData) -> void:
	is_reloading = true
	var base_reload: float = w_data.reload_duration if w_data != null else 1.5
	var reload_speed_mult: float = maxf(0.3, _get_roguelike_stat(&"weapon", &"reload_speed_mult", 1.0))
	_reload_timer = base_reload / reload_speed_mult
	_trigger_reload_fx_rpc.rpc(active_weapon_index, _reload_timer)


func compute_weapon_muzzle_world_pos(w_idx: int, aim_dir_horiz: Vector3, use_fps: bool) -> Vector3:
	if use_fps:
		var is_headless: bool = DisplayServer.get_name().to_lower().contains("headless")
		var eye_origin: Vector3 = _get_fps_eye_origin()
		var raw_muzzle: Vector3
		if is_local_owner() and fps_viewmodel_rig != null and fps_camera_3d != null and not is_headless:
			raw_muzzle = fps_viewmodel_rig.get_world_muzzle_position(fps_camera_3d, w_idx, get_ads_blend())
		else:
			var aim_target: Vector3 = input_state.aim_world_pos if input_state != null else (eye_origin + aim_dir_horiz * 20.0)
			var to_aim: Vector3 = aim_target - eye_origin
			var look_dir: Vector3 = to_aim.normalized() if to_aim.length_squared() > 0.001 else aim_dir_horiz.normalized()
			var right_ax: Vector3 = look_dir.cross(Vector3.UP)
			if right_ax.length_squared() < 0.0001:
				right_ax = Vector3.RIGHT
			else:
				right_ax = right_ax.normalized()
			var up_ax: Vector3 = right_ax.cross(look_dir).normalized()
			var ads_amt: float = 1.0 if (input_state != null and input_state.is_ads) else 0.0
			var ads_fov_mult: float = get_sniper_zoom_fov_multiplier() if w_idx == 3 else FPSViewmodelBuilder.ADS_FOV_MULTIPLIERS[clampi(w_idx, 0, 3)]
			var effective_fov: float = fps_fov_deg * lerpf(1.0, ads_fov_mult, ads_amt)
			var local_m: Vector3 = FPSViewmodelRig.compute_analytical_fps_muzzle_local(w_idx, ads_amt, effective_fov)
			raw_muzzle = eye_origin + right_ax * local_m.x + up_ax * local_m.y + look_dir * (-local_m.z)
		var world_3d: World3D = get_world_3d()
		if world_3d != null:
			var space_fps: PhysicsDirectSpaceState3D = world_3d.direct_space_state
			if space_fps != null and raw_muzzle.distance_squared_to(eye_origin) > 0.0004:
				var q_fps := PhysicsRayQueryParameters3D.create(eye_origin, raw_muzzle, 1 | 2)
				q_fps.collide_with_areas = false
				q_fps.collide_with_bodies = true
				var hit_fps: Dictionary = space_fps.intersect_ray(q_fps)
				if not hit_fps.is_empty():
					var h_pos: Vector3 = hit_fps.get("position", raw_muzzle)
					raw_muzzle = h_pos - (raw_muzzle - eye_origin).normalized() * 0.06
		return raw_muzzle

	var shoulder_origin: Vector3 = global_position + Vector3(0.0, 1.32, 0.0)
	var raw_iso_muzzle: Vector3
	if _weapon_attached_to_bone and muzzle_point != null and muzzle_point.is_inside_tree():
		raw_iso_muzzle = muzzle_point.global_position
	elif muzzle_point != null:
		raw_iso_muzzle = global_position + muzzle_point.position.rotated(Vector3.UP, aim_yaw)
	else:
		var right_iso := Vector3(-aim_dir_horiz.z, 0.0, aim_dir_horiz.x).normalized()
		raw_iso_muzzle = global_position + Vector3(0.0, 1.34, 0.0) + right_iso * 0.30 + aim_dir_horiz * 1.15
	var world_iso: World3D = get_world_3d()
	if world_iso != null:
		var space_iso: PhysicsDirectSpaceState3D = world_iso.direct_space_state
		if space_iso != null and raw_iso_muzzle.distance_squared_to(shoulder_origin) > 0.0004:
			var q_iso := PhysicsRayQueryParameters3D.create(shoulder_origin, raw_iso_muzzle, 1 | 2)
			q_iso.collide_with_areas = false
			q_iso.collide_with_bodies = true
			var hit_iso: Dictionary = space_iso.intersect_ray(q_iso)
			if not hit_iso.is_empty():
				var h_iso_pos: Vector3 = hit_iso.get("position", raw_iso_muzzle)
				raw_iso_muzzle = h_iso_pos - (raw_iso_muzzle - shoulder_origin).normalized() * 0.06
	return raw_iso_muzzle


func _fire_weapon(w_data: WeaponData) -> void:
	ammo_in_mag -= 1
	if active_weapon_index < _weapon_mags.size():
		_weapon_mags[active_weapon_index] = ammo_in_mag
	var eff_rate: float = _get_roguelike_stat(&"weapon", &"fire_rate_mult", w_data.fire_rate)
	_fire_cooldown = 1.0 / maxf(0.1, eff_rate)

	var aim_dir := Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
	if _shot_recoil_weapon != active_weapon_index:
		_shot_recoil = 0.0
		_shot_recoil_weapon = active_weapon_index
	var ads: bool = input_state != null and input_state.is_fps_aim and input_state.is_ads
	var kick: float = FPSViewmodelRig.WEAPON_KICK[active_weapon_index] * get_recoil_multiplier()
	var spread_rad: float = deg_to_rad(w_data.spread_degrees * (1.0 + _shot_recoil))
	_shot_recoil = minf(_shot_recoil + kick * (0.33 if ads else 0.51), 1.6)
	if ads:
		spread_rad *= 0.24 if w_data.id == &"assault_rifle" else 0.45
		if is_crouched:
			spread_rad *= 0.84
	var yaw_jitter: float = randf_range(-spread_rad * 0.5, spread_rad * 0.5)
	var use_fps_fire: bool = (input_state != null and input_state.is_fps_aim)
	var spawn_pos: Vector3 = compute_weapon_muzzle_world_pos(active_weapon_index, aim_dir, use_fps_fire)
	var shot_dir: Vector3
	if use_fps_fire:
		var eye_origin: Vector3 = _get_fps_eye_origin()
		var target: Vector3 = input_state.aim_world_pos
		var sightline: Vector3 = eye_origin.direction_to(target)
		if sightline.dot(target - spawn_pos) < 0.06:
			# A target inside the muzzle offset must still be hit from in front of the player.
			spawn_pos = eye_origin
		var to_target: Vector3 = target - spawn_pos
		var base_dir: Vector3 = to_target.normalized() if to_target.length_squared() > 0.0001 else aim_dir
		var pitch_jitter: float = randf_range(-spread_rad * 0.275, spread_rad * 0.275)
		var right_axis: Vector3 = base_dir.cross(Vector3.UP)
		if right_axis.length_squared() < 0.0001:
			right_axis = Vector3.RIGHT
		else:
			right_axis = right_axis.normalized()
		shot_dir = base_dir.rotated(Vector3.UP, yaw_jitter).rotated(right_axis, pitch_jitter).normalized()
	else:
		var base_iso_dir: Vector3 = aim_dir
		if input_state != null:
			var target_y: float = (input_state.aim_world_pos.y + 0.95) if absf(input_state.aim_world_pos.y - global_position.y) >= 0.4 else global_position.y + 0.60
			if input_state.aim_at_enemy:
				target_y = input_state.aim_world_pos.y
			var iso_target := Vector3(input_state.aim_world_pos.x, target_y, input_state.aim_world_pos.z)
			var delta_iso: Vector3 = iso_target - spawn_pos
			var horiz_len: float = Vector2(delta_iso.x, delta_iso.z).length()
			if horiz_len >= 1.8 or (horiz_len > 0.05 and input_state.aim_at_enemy):
				var flat_dir := Vector3(delta_iso.x / horiz_len, 0.0, delta_iso.z / horiz_len)
				var pitch_y: float = clampf(delta_iso.y / horiz_len, -0.78, 0.78)
				base_iso_dir = Vector3(flat_dir.x, pitch_y, flat_dir.z).normalized()
		shot_dir = base_iso_dir.rotated(Vector3.UP, yaw_jitter).normalized()

	last_shot_muzzle_pos = spawn_pos
	last_shot_dir = shot_dir

	var base_pierce: int = 2 if w_data.tags.has(&"perfuracao") else 0
	var pierce: int = maxi(0, roundi(_get_roguelike_stat(&"weapon", &"pierce_count", float(base_pierce))))
	var eff_damage: float = _get_roguelike_stat(&"weapon", &"damage_mult", w_data.base_damage) * get_marksman_damage_multiplier()
	var eff_aoe: float = _get_roguelike_stat(&"weapon", &"aoe_radius_mult", w_data.aoe_radius) if w_data.aoe_radius > 0.0 else 0.0
	var intrinsic_elem: int = get_weapon_intrinsic_element(active_weapon_index)
	var apply_burn: bool = _has_roguelike_tag(&"burn_on_hit") or intrinsic_elem == WEAPON_ELEM_BURN
	var apply_shock: bool = _has_roguelike_tag(&"shock_on_hit") or intrinsic_elem == WEAPON_ELEM_SHOCK
	var apply_slow: bool = _has_roguelike_tag(&"slow_on_hit") or intrinsic_elem == WEAPON_ELEM_CRYO

	var style: StringName = &"bullet"
	var flight_range: float = w_data.range_meters
	if w_data.id == &"plasma_rifle":
		style = &"plasma"
	elif w_data.id == &"grenade_launcher":
		style = &"grenade"
		if not use_fps_fire and input_state != null:
			flight_range = clampf(spawn_pos.distance_to(input_state.aim_world_pos), 0.5, flight_range)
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
			flight_range,
			true,
			peer_id,
			&"weapon",
			eff_aoe,
			pierce,
			style,
			apply_burn,
			apply_shock,
			apply_slow
		)
	else:
		_trigger_muzzle_fx_rpc.rpc(active_weapon_index, spawn_pos, shot_dir)

	if ammo_in_mag <= 0:
		_start_reload(w_data)


func _process_equipments() -> void:
	if input_state == null:
		return

	var e1_just: bool = input_state.equip_1_pressed and not _prev_equip_1_pressed
	_prev_equip_1_pressed = input_state.equip_1_pressed
	if e1_just and equip_1_cooldown_left <= 0.0 and equip_slot_1_data != null:
		equip_1_cooldown_left = equip_slot_1_data.cooldown * equipment_cooldown_multiplier
		_throw_frag_grenade(equip_slot_1_data)

	var e2_just: bool = input_state.equip_2_pressed and not _prev_equip_2_pressed
	_prev_equip_2_pressed = input_state.equip_2_pressed
	if e2_just and equip_2_cooldown_left <= 0.0 and equip_slot_2_data != null:
		equip_2_cooldown_left = equip_slot_2_data.cooldown * equipment_cooldown_multiplier
		_deploy_portable_mine(equip_slot_2_data)


func _throw_frag_grenade(equip_data: EquipmentData) -> void:
	var aim_dir: Vector3 = compute_fps_forward_dir(fps_yaw_rad, fps_pitch_rad) if is_fps_mode() else Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
	if is_fps_mode():
		aim_dir = (aim_dir + Vector3(0.0, 0.08, 0.0)).normalized()
	var spawn_pos: Vector3 = global_position + Vector3(0.0, 1.35 if is_fps_mode() else 1.05, 0.0) + aim_dir * 0.9
	var target_dist: float = clampf(global_position.distance_to(get_aim_world_position()), 3.0, 18.0)
	var g_elem: int = get_effective_grenade_element()
	var g_burn: bool = g_elem == WEAPON_ELEM_BURN
	var g_shock: bool = g_elem == WEAPON_ELEM_SHOCK
	var g_slow: bool = g_elem == WEAPON_ELEM_CRYO
	var g_radius: float = equip_data.effect_radius + (0.75 if g_elem != WEAPON_ELEM_NONE else 0.0)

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
			g_radius,
			0,
			&"grenade",
			g_burn,
			g_shock,
			g_slow
		)


func _deploy_portable_mine(equip_data: EquipmentData) -> void:
	var forward_dir := Vector3(sin(aim_yaw), 0.0, cos(aim_yaw)).normalized()
	var ahead: Vector3 = global_position + forward_dir * 1.4
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.5, ahead - Vector3.UP * 1.4, 1 | 2)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	var mine_pos: Vector3 = hit.get("position", global_position)
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_mine_server"):
		match_world.call("spawn_mine_server", peer_id, mine_pos, equip_data)


func _process_interaction(delta: float) -> void:
	if input_state == null or not input_state.interact_held:
		interaction_progress = 0.0
		_revive_progress = 0.0
		_repair_accumulator = 0.0
		return

	var match_world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if match_world == null:
		return
	if match_world.expedition != null and match_world.expedition.can_operate_console(self):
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

	if match_world.map_root.woods != null and match_world.map_root.woods.try_unlock_lab(self):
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


func _score_structure_for_interaction(s: DefenseStructure, dist: float) -> float:
	if not is_fps_mode():
		return -dist
	var eye_pos: Vector3 = global_position + Vector3.UP * get_posture_eye_height()
	var to_s: Vector3 = (s.global_position + Vector3(0.0, 1.0, 0.0) - eye_pos).normalized()
	var fwd_dir: Vector3 = compute_fps_forward_dir(fps_yaw_rad, fps_pitch_rad)
	var look_dot: float = fwd_dir.dot(to_s)
	return -dist + 10.0 * maxf(0.0, look_dot - 0.55)


func _find_nearest_damaged_structure() -> DefenseStructure:
	var best: DefenseStructure = null
	var best_score: float = -INF
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not s.needs_repair():
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= REPAIR_RADIUS:
			var sc: float = _score_structure_for_interaction(s, d)
			if sc > best_score:
				best_score = sc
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
		_cancel_weapon_reload()
		downed_timer = DOWNED_DURATION
		interaction_progress = 0.0
		active_hazard = &""
		_hazard_move_mult = 1.0
		_emit_local_state_if_changed()


func apply_damage(amount: float, _attacker_peer_id: int = 0, _source_type: StringName = &"enemy", source_world_pos: Vector3 = Vector3.INF) -> void:
	if not NetworkManager.is_host():
		return
	if life_state != LifeState.ALIVE or amount <= 0.0:
		return
	if _dash_timer > 0.0:
		return

	var mitigated: float = maxf(1.0, _get_roguelike_stat(&"player", &"damage_taken_mult", amount))
	health = maxf(0.0, health - mitigated)
	_notify_damage_fx_rpc.rpc_id(peer_id, 0.35)
	if source_world_pos.is_finite():
		_notify_directional_damage_rpc.rpc_id(peer_id, source_world_pos, 0.35)
	if health <= 0.0:
		if mounted_turret_uid > 0:
			var mw := get_tree().get_first_node_in_group(&"match_world")
			if mw != null and mw.get("building_manager") != null:
				mw.building_manager.dismount_player_server(peer_id)
		life_state = LifeState.DOWNED
		_cancel_weapon_reload()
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
	_reload_timer = 0.0
	_reload_visual_duration = 0.0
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
	if _model_pistol != null:
		_model_pistol.visible = (active_weapon_index == WEAPON_PISTOL_INDEX)
	if NetworkManager.is_host():
		var intr_e: int = get_weapon_intrinsic_element(active_weapon_index)
		if intr_e != WEAPON_ELEM_NONE and weapon_element_mode != intr_e:
			weapon_element_mode = intr_e
			_apply_weapon_visual_evolution(true)


func _build_world_pistol_model() -> void:
	if weapon_rig == null or _model_pistol != null:
		return
	_model_pistol = Node3D.new()
	_model_pistol.name = "ModelPistol"
	_model_pistol.visible = (active_weapon_index == WEAPON_PISTOL_INDEX)
	weapon_rig.add_child(_model_pistol)
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var slide_mat := StandardMaterial3D.new()
	slide_mat.albedo_color = Color(0.24, 0.28, 0.34)
	slide_mat.metallic = 0.84
	slide_mat.roughness = 0.30
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.18, 0.21, 0.16)
	grip_mat.roughness = 0.65
	var slide := MeshInstance3D.new()
	var sm := BoxMesh.new()
	sm.size = Vector3(0.07, 0.08, 0.42)
	slide.mesh = sm
	slide.position = Vector3(0.0, 0.05, 0.20)
	slide.material_override = slide_mat
	_model_pistol.add_child(slide)
	var grip := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.06, 0.18, 0.09)
	grip.mesh = gm
	grip.position = Vector3(0.0, -0.05, 0.05)
	grip.rotation_degrees.x = 16.0
	grip.material_override = grip_mat
	_model_pistol.add_child(grip)


func refresh_roguelike_stats() -> void:
	if not NetworkManager.is_host():
		return
	var prev_max: float = max_health
	max_health = _get_roguelike_stat(&"player", &"max_hp_flat", 100.0)
	if max_health > prev_max and life_state == LifeState.ALIVE:
		health = minf(max_health, health + (max_health - prev_max))
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null:
		var rogue := match_world.get_node_or_null("MatchSystems/RoguelikeManager") as RoguelikeManager
		if rogue != null:
			var card_count: int = rogue.get_player_cards(peer_id).size()
			var intrinsic_elem: int = get_weapon_intrinsic_element(active_weapon_index)
			var base_tier: int = 0 if card_count == 0 else (1 if card_count <= 2 else (2 if card_count <= 4 else 3))
			weapon_visual_tier = maxi(base_tier, 1 if intrinsic_elem != WEAPON_ELEM_NONE else 0)
			if intrinsic_elem != WEAPON_ELEM_NONE:
				weapon_element_mode = intrinsic_elem
			elif rogue.player_has_tag(peer_id, &"slow_on_hit"):
				weapon_element_mode = WEAPON_ELEM_CRYO
			elif rogue.player_has_tag(peer_id, &"shock_on_hit"):
				weapon_element_mode = WEAPON_ELEM_SHOCK
			elif rogue.player_has_tag(peer_id, &"burn_on_hit"):
				weapon_element_mode = WEAPON_ELEM_BURN
			else:
				weapon_element_mode = WEAPON_ELEM_NONE
	var prev_max_ammo: int = max_ammo
	var w_data_cur: WeaponData = get_active_weapon_data()
	if w_data_cur != null:
		var new_max_ammo: int = maxi(1, roundi(_get_roguelike_stat(&"weapon", &"mag_size_mult", float(w_data_cur.magazine_size))))
		max_ammo = new_max_ammo
		if new_max_ammo > prev_max_ammo:
			var delta_ammo: int = new_max_ammo - prev_max_ammo
			ammo_in_mag = mini(max_ammo, ammo_in_mag + delta_ammo)
			if active_weapon_index >= 0 and active_weapon_index < _weapon_mags.size():
				_weapon_mags[active_weapon_index] = ammo_in_mag
	_apply_weapon_visual_evolution(true)


static func get_weapon_tier_label(tier: int) -> String:
	match clampi(tier, 0, 3):
		1:
			return "MK.II"
		2:
			return "MK.III"
		3:
			return "MK.IV"
		_:
			return "MK.I"


static func get_weapon_element_label(elem_mode: int) -> String:
	match clampi(elem_mode, 0, 3):
		WEAPON_ELEM_BURN:
			return "FOGO"
		WEAPON_ELEM_SHOCK:
			return "CHOQUE"
		WEAPON_ELEM_CRYO:
			return "CRIO"
		_:
			return ""


func set_weapon_visual_evolution_for_test(tier: int, elem_mode: int) -> void:
	weapon_visual_tier = clampi(tier, 0, 3)
	weapon_element_mode = clampi(elem_mode, 0, 3)
	_apply_weapon_visual_evolution(true)


func _build_world_weapon_evo_accent() -> void:
	if weapon_rig == null or _world_evo_node != null:
		return
	_world_evo_node = Node3D.new()
	_world_evo_node.name = "WorldWeaponEvoAccent"
	_world_evo_node.visible = false
	weapon_rig.add_child(_world_evo_node)

	_world_evo_mat = StandardMaterial3D.new()
	_world_evo_mat.albedo_color = Color(1.0, 0.72, 0.24)
	_world_evo_mat.emission_enabled = true
	_world_evo_mat.emission = Color(1.0, 0.72, 0.24)
	_world_evo_mat.emission_energy_multiplier = 2.2
	_world_evo_mat.roughness = 0.24

	for side_s: float in [-1.0, 1.0]:
		var strip := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.025, 0.035, 0.34)
		strip.mesh = box
		strip.material_override = _world_evo_mat
		strip.position = Vector3(side_s * 0.11, 0.05, 0.22)
		_world_evo_node.add_child(strip)


func _apply_weapon_visual_evolution(force: bool = false) -> void:
	if not force and _last_applied_weapon_tier == weapon_visual_tier and _last_applied_weapon_elem == weapon_element_mode:
		return
	_last_applied_weapon_tier = weapon_visual_tier
	_last_applied_weapon_elem = weapon_element_mode
	if fps_viewmodel_rig != null:
		fps_viewmodel_rig.set_weapon_evolution(weapon_visual_tier, weapon_element_mode)
	if _world_evo_node != null:
		_world_evo_node.visible = (weapon_visual_tier >= 1) or (weapon_element_mode > 0)
		if _world_evo_mat != null:
			var col: Color = FPSViewmodelRig.get_element_color(weapon_element_mode, active_weapon_index)
			_world_evo_mat.albedo_color = col
			_world_evo_mat.emission = col


func get_nearby_context_prompt(core_node: CoreMachine, my_scrap: int, using_gamepad: bool) -> String:
	if mounted_turret_uid > 0:
		var exit_key: String = "[X / B / A]" if using_gamepad else "[G / ALT / ESC]"
		var operated := _find_structure_by_uid(mounted_turret_uid)
		if operated != null and operated.emp_jammed_timer > 0.0:
			return "%s | %s para SAIR" % [DefenseStructure.EMP_STATUS, exit_key]
		return "OPERANDO TORRETA (+30%% CADÊNCIA • +15%% DANO) — %s para SAIR" % exit_key
	var interact_key: String = "[Y]" if using_gamepad else "[E]"
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world != null and world.expedition != null and world.expedition.can_operate_console(self):
		return "Segure %s para ENERGIZAR O CORE" % interact_key
	var upgrade_key: String = "[B]" if using_gamepad else "[U]"
	var ctrl_key: String = "Segurar [X]" if using_gamepad else "[G]"
	if _find_nearest_downed_ally() != null:
		return "Segure %s para REANIMAR aliado abatido" % interact_key
	if world != null and world.map_root.woods != null and world.map_root.woods.can_unlock_lab(self):
		return "%s  ABRIR LABORATÓRIO B-07" % interact_key
	var near_relay := _find_nearest_active_relay()
	if near_relay != null:
		return "Segure %s para ATIVAR RELÉ DE COMUNICAÇÃO (%d%%)" % [interact_key, roundi(near_relay.activation_progress * 100.0)]
	if core_node != null and core_node.needs_repair() and global_position.distance_to(core_node.global_position) <= REPAIR_RADIUS:
		return "Segure %s para REPARAR o CORE (%.0f/%.0f)" % [interact_key, core_node.hull, core_node.max_hull]
	var dmg_s: DefenseStructure = _find_nearest_damaged_structure()
	if dmg_s != null:
		var repair_name: String = dmg_s.structure_data.display_name if dmg_s.structure_data != null else "Estrutura"
		return "Segure %s para REPARAR %s%s" % [interact_key, repair_name, _emp_prompt_suffix(dmg_s)]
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
		return "%s Evoluir %s (%s)%s%s%s%s" % [upgrade_key, s_name, status_str, _emp_prompt_suffix(upg_s), focus_hint, ctrl_hint, dism_hint]
	var prio_s: DefenseStructure = find_nearest_turret_for_priority()
	if prio_s != null:
		var focus_btn2: String = "[Y]" if using_gamepad else "[T]"
		var ctrl_hint2: String = (" | %s Controlar" % ctrl_key) if prio_s.supports_manual_control() else ""
		var dism_hint2: String = " | Segurar %s Desmontar (+%d)" % ["[B]" if using_gamepad else "[V]", prio_s.get_dismantle_refund()] if prio_s.owner_peer_id == peer_id else ""
		return "%s Foco: %s%s%s%s" % [focus_btn2, prio_s.get_target_priority_label(), _emp_prompt_suffix(prio_s), ctrl_hint2, dism_hint2]
	var oc_s: DefenseStructure = _find_nearest_overclockable_structure()
	if oc_s != null:
		return "%s %s para ativar SOBRECARGA da torreta" % ["Segure" if using_gamepad else "Pressione", interact_key]
	return ""


func _emp_prompt_suffix(structure: DefenseStructure) -> String:
	return " | " + DefenseStructure.EMP_STATUS if structure.emp_jammed_timer > 0.0 else ""


func find_nearest_controllable_turret(radius: float = 5.2) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_score: float = -INF
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not s.supports_manual_control():
			continue
		if s.operator_peer_id > 0 and s.operator_peer_id != peer_id:
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= radius:
			var sc: float = _score_structure_for_interaction(s, d)
			if sc > best_score:
				best_score = sc
				best = s
	return best


func find_nearest_upgradeable_structure(radius: float = 5.0) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_score: float = -INF
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or not s.can_upgrade():
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= radius:
			var sc: float = _score_structure_for_interaction(s, d)
			if sc > best_score:
				best_score = sc
				best = s
	return best


func find_nearest_turret_for_priority(radius: float = 5.0) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_score: float = -INF
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or s.health <= 0.0 or s is DefenseBarrier:
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= radius:
			var sc: float = _score_structure_for_interaction(s, d)
			if sc > best_score:
				best_score = sc
				best = s
	return best


func find_nearest_owned_structure(radius: float = 5.0) -> DefenseStructure:
	var best: DefenseStructure = null
	var best_score: float = -INF
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var s := node as DefenseStructure
		if s == null or s.health <= 0.0 or s.owner_peer_id != peer_id:
			continue
		var d: float = global_position.distance_to(s.global_position)
		if d <= radius:
			var sc: float = _score_structure_for_interaction(s, d)
			if sc > best_score:
				best_score = sc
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
	_apply_weapon_visual_evolution(false)
	_update_flashlight_visuals()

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
	if _has_external_soldier and _soldier_anim_tree != null and life_state == LifeState.ALIVE and not dashing_vis and not is_swimming and mounted_turret_uid <= 0 and interaction_progress <= 0.02:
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
		elif is_swimming:
			var swim_cands: Array[String]
			if is_submerged:
				swim_cands = ["dive", "Dive", "swim_move", "Swim_Move", "Swimming", "Walk", "Idle"]
			elif _is_locomoting:
				swim_cands = ["swim_move", "Swim_Move", "Swimming", "Walk", "Idle"]
			else:
				swim_cands = ["swim_idle", "Swim_Idle", "Treading_Water", "Idle_Neutral", "Idle"]
			AssetSwapHelper.play_best_animation(_soldier_anim_player, swim_cands, true, 0.20, 0.92 if _is_locomoting else 0.72)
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
				spd_scale = clampf((smooth_speed / MOVE_SPEED) * 0.78, 0.64, 1.16 if is_sprinting else 0.84)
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
	_update_world_reload_pose(delta)

	if ground_ring != null:
		ground_ring.visible = (life_state != LifeState.DEAD_WAITING_ROUND) and not (is_local_owner() and is_fps_mode())

	if visual_rig != null:
		var target_yaw: float = aim_yaw
		if dashing_vis and _smoothed_move_vel.length_squared() > 0.04:
			target_yaw = atan2(_smoothed_move_vel.x, _smoothed_move_vel.y)
		visual_rig.rotation.y = lerp_angle(visual_rig.rotation.y, target_yaw, minf(1.0, delta * 18.0)) if delta > 0.0 else target_yaw
		visual_rig.visible = life_state != LifeState.DEAD_WAITING_ROUND
		var pose_scale_y: float = 0.70 if is_crouched and life_state == LifeState.ALIVE else 1.0
		visual_rig.scale.y = lerpf(visual_rig.scale.y, pose_scale_y, clampf(delta * 14.0, 0.0, 1.0))
		if life_state == LifeState.DOWNED:
			visual_rig.position.y = -0.35
			visual_rig.rotation.x = deg_to_rad(68.0)
			visual_rig.rotation.z = 0.0
		elif is_swimming:
			# Fallback procedural de nado/mergulho em 3ª pessoa (sincronizado via ServerSync no Co-op)
			_swim_cycle += delta * (5.6 if _is_locomoting else 2.6)
			if _is_locomoting and is_local_owner():
				_swim_stroke_audio_cd = maxf(0.0, _swim_stroke_audio_cd - delta)
				if _swim_stroke_audio_cd <= 0.0:
					_swim_stroke_audio_cd = 0.62
					AudioManager.play_swim_stroke(global_position)
			var target_swim_pitch: float = deg_to_rad(72.0 if is_submerged else (58.0 if _is_locomoting else 22.0))
			var target_swim_roll: float = sin(_swim_cycle) * (0.18 if _is_locomoting else 0.06)
			_visual_lean_x = lerpf(_visual_lean_x, target_swim_pitch, minf(1.0, delta * 8.0))
			_visual_lean_z = lerpf(_visual_lean_z, target_swim_roll, minf(1.0, delta * 8.0))
			visual_rig.position.y = lerpf(visual_rig.position.y, 0.58 + sin(_swim_cycle * 0.7) * 0.06, minf(1.0, delta * 8.0))
			visual_rig.rotation.x = _visual_lean_x
			visual_rig.rotation.z = _visual_lean_z
		else:
			visual_rig.position.y = lerpf(visual_rig.position.y, 0.0, minf(1.0, delta * 14.0))
			var want_lean_x: float = 0.22 if dashing_vis else 0.0
			var want_lean_z: float = 0.0
			if not dashing_vis and _is_locomoting and delta > 0.0:
				var move_n := Vector3(_smoothed_move_vel.x, 0.0, _smoothed_move_vel.y).normalized()
				var right_v := Vector3(cos(aim_yaw), 0.0, -sin(aim_yaw))
				var fwd_v := Vector3(sin(aim_yaw), 0.0, cos(aim_yaw))
				want_lean_x = clampf(move_n.dot(fwd_v) * 0.11, -0.11, 0.11)
				want_lean_z = clampf(-move_n.dot(right_v) * 0.14, -0.14, 0.14)
			if is_crouched or is_sprinting:
				want_lean_x += 0.12
			_visual_lean_x = lerpf(_visual_lean_x, want_lean_x, minf(1.0, delta * 14.0))
			_visual_lean_z = lerpf(_visual_lean_z, want_lean_z, minf(1.0, delta * 14.0))
			visual_rig.rotation.x = _visual_lean_x
			visual_rig.rotation.z = _visual_lean_z

	if status_label != null:
		status_label.visible = not (is_local_owner() and is_fps_mode())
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


func play_synchronized_shot_fx(w_idx: int, muzzle_world_pos: Vector3, _shot_dir: Vector3 = Vector3.FORWARD) -> void:
	_muzzle_flash_timer = 0.055
	var stability: float = get_recoil_multiplier()
	var kick: float = FPSViewmodelRig.WEAPON_KICK[clampi(w_idx, 0, FPSViewmodelRig.WEAPON_KICK.size() - 1)] * stability
	_recoil_offset = 0.14 * kick
	if _muzzle_star_rig != null:
		_muzzle_star_rig.rotation.z = randf_range(0.0, TAU)
	var sfx_id: StringName = AudioManager.get_weapon_fire_sfx_id(w_idx)
	var now_ms: int = Time.get_ticks_msec()
	last_shot_fx_seq += 1
	last_shot_fx_weapon_idx = w_idx
	last_shot_fx_muzzle_pos = muzzle_world_pos
	last_shot_fx_sfx_id = sfx_id
	last_shot_fx_tick_msec = now_ms
	if is_local_owner():
		add_camera_trauma(0.075 * kick)
		if is_fps_mode() and fps_viewmodel_rig != null:
			fps_viewmodel_rig.trigger_fire(w_idx, stability)
		AudioManager.play_sfx(sfx_id, 0.05, 0.0, peer_id)
	else:
		AudioManager.play_sfx_3d(sfx_id, muzzle_world_pos, 0.06, 0.0, peer_id)
	if w_idx in [0, 3]:
		var eject_right := Vector3(-cos(aim_yaw), 0.0, sin(aim_yaw))
		var eject_point: Vector3 = global_position + Vector3.UP * (1.08 if is_crouched else 1.43) + eject_right * 0.24
		AudioManager.schedule_casing(self, eject_point, eject_right, is_local_owner())


func get_recoil_multiplier() -> float:
	return _get_roguelike_stat(&"weapon", &"recoil_mult", 1.0)


@rpc("authority", "call_local", "unreliable")
func _trigger_muzzle_fx_rpc(w_idx: int, muzzle_pos: Vector3 = Vector3.ZERO, shot_dir: Vector3 = Vector3.FORWARD) -> void:
	play_synchronized_shot_fx(w_idx, muzzle_pos if muzzle_pos != Vector3.ZERO else global_position, shot_dir)


@rpc("authority", "call_local", "reliable")
func _trigger_reload_fx_rpc(w_idx: int, duration: float) -> void:
	_reload_visual_weapon = w_idx
	_reload_visual_duration = duration
	_reload_visual_elapsed = 0.0
	_reload_visual_progress = 0.0
	_reload_visual_cue_mask = 0


func _cancel_weapon_reload() -> void:
	if not is_reloading:
		return
	is_reloading = false
	_reload_timer = 0.0
	_cancel_reload_fx_rpc.rpc()


@rpc("authority", "call_local", "reliable")
func _cancel_reload_fx_rpc() -> void:
	_reload_visual_duration = 0.0


func _update_reload_presentation(delta: float) -> void:
	if _reload_visual_duration <= 0.0:
		return
	if life_state != LifeState.ALIVE:
		_reload_visual_duration = 0.0
		return
	if active_weapon_index != _reload_visual_weapon:
		# The reliable reload event can arrive before the selected-weapon state.
		if NetworkManager.is_host() or _reload_visual_elapsed >= 0.18:
			_reload_visual_duration = 0.0
		else:
			_reload_visual_elapsed += delta
		return

	# Avança o relógio visual suavemente a cada frame de render (120+ FPS); respeita pausa determinística em testes
	if NetworkManager.is_host() and not is_physics_processing():
		_reload_visual_elapsed = _reload_visual_duration - maxf(0.0, _reload_timer)
	else:
		_reload_visual_elapsed += delta
		if NetworkManager.is_host():
			var auth_elapsed: float = _reload_visual_duration - maxf(0.0, _reload_timer)
			if absf(_reload_visual_elapsed - auth_elapsed) > 0.065:
				_reload_visual_elapsed = lerpf(_reload_visual_elapsed, auth_elapsed, minf(1.0, delta * 18.0))
	_reload_visual_progress = clampf(_reload_visual_elapsed / _reload_visual_duration, 0.0, 1.0)
	for i: int in FPSViewmodelRig.RELOAD_CUE_PHASES.size():
		var flag: int = 1 << i
		if _reload_visual_progress >= FPSViewmodelRig.RELOAD_CUE_PHASES[i] and (_reload_visual_cue_mask & flag) == 0:
			_reload_visual_cue_mask |= flag
			var cue: StringName = FPSViewmodelRig.get_reload_cue_id(i, _reload_visual_weapon)
			if is_local_owner():
				AudioManager.play_sfx(cue, 0.035)
			else:
				AudioManager.play_sfx_3d(cue, weapon_rig.global_position if weapon_rig != null else global_position, 0.045)
	if _reload_visual_progress >= 1.0:
		_reload_visual_duration = 0.0


func _update_world_reload_pose(delta: float) -> void:
	if weapon_rig == null:
		return
	var loading: bool = _reload_visual_duration > 0.0
	var pose: Dictionary = FPSViewmodelRig.evaluate_reload_pose(_reload_visual_progress, _reload_visual_weapon) if loading else {}
	var move: Vector3 = pose.get("weapon_pos", Vector3.ZERO)
	var tilt: Vector3 = pose.get("weapon_rot", Vector3.ZERO)
	var breath: float = sin(_idle_breath_t) * 0.015 if _weapon_attached_to_bone and not _is_locomoting else 0.0
	_recoil_offset = maxf(0.0, _recoil_offset - delta * 1.3)
	var recoil: float = _recoil_offset * (0.48 if _weapon_attached_to_bone else 1.0)
	var target_pos: Vector3 = _weapon_base_pos + (Vector3(-move.x * 1.55, move.y * 0.65 + breath, -move.z - recoil) * weapon_rig.scale)
	var target_rot: Vector3 = _weapon_base_rot + Vector3(-tilt.x + _weapon_switch_kick, tilt.y * 0.72, -tilt.z * 0.84)
	var follow: float = 1.0 - exp(-delta * 28.0)
	weapon_rig.position = weapon_rig.position.lerp(target_pos, follow)
	weapon_rig.rotation = weapon_rig.rotation.lerp(target_rot, follow)
	_update_world_reload_parts(pose, loading)

	if _reload_arm_ik == null:
		return
	var grip_blend: float = 0.0
	if loading:
		var p: float = _reload_visual_progress
		grip_blend = smoothstep(0.0, 0.12, p) * (1.0 - smoothstep(0.87, 1.0, p))
		if _reload_left_hand != null:
			var hand: Vector3 = pose["hand_pos"]
			if _reload_visual_weapon == 0:
				_reload_left_hand.position = Vector3(-hand.x + 0.055, hand.y * 1.12 + 0.045, -hand.z - 0.09)
			else:
				_reload_left_hand.position = Vector3(-hand.x * 1.7 + 0.06, hand.y * 1.6 - 0.035, -hand.z * 1.35 + 0.115)
	_reload_arm_influence = lerpf(_reload_arm_influence, grip_blend, follow)
	_reload_arm_ik.influence = _reload_arm_influence
	_reload_arm_ik.active = _reload_arm_influence > 0.002


func _update_world_reload_parts(pose: Dictionary, loading: bool) -> void:
	var moving_mag: int = _reload_visual_weapon if loading and _world_reload_magazines.has(_reload_visual_weapon) else -1
	if _world_magazine_in_motion != -1 and _world_magazine_in_motion != moving_mag:
		var previous: Node3D = _world_reload_magazines[_world_magazine_in_motion]
		previous.position = _world_magazine_rests[_world_magazine_in_motion]
		previous.visible = true
	_world_magazine_in_motion = moving_mag
	if moving_mag != -1:
		var magazine: Node3D = _world_reload_magazines[moving_mag]
		var parent_basis: Basis = (magazine.get_parent() as Node3D).global_basis
		var offset: Vector3 = pose["mag_offset"]
		var world_offset: Vector3 = weapon_rig.global_basis * Vector3(-offset.x, offset.y, -offset.z)
		magazine.position = _world_magazine_rests[moving_mag] + parent_basis.inverse() * world_offset
		magazine.visible = pose["mag_visible"]
	if _world_reload_bolt != null:
		var bolt_offset: float = float(pose["bolt_z"]) if loading and _reload_visual_weapon == 0 else 0.0
		_world_reload_bolt.position.z = _world_bolt_rest_z + bolt_offset


@rpc("authority", "call_local", "unreliable")
func _notify_damage_fx_rpc(trauma: float) -> void:
	if is_local_owner():
		add_camera_trauma(trauma)
		EventBus.local_player_damaged.emit(trauma)


@rpc("authority", "call_local", "unreliable")
func _notify_directional_damage_rpc(source_world_pos: Vector3, trauma: float) -> void:
	if is_local_owner():
		EventBus.local_player_damaged_from.emit(source_world_pos, trauma)


@rpc("authority", "call_local", "reliable")
func _notify_hazard_state_rpc(hazard_id: StringName, active: bool) -> void:
	active_hazard = hazard_id if active else &""
	if is_local_owner():
		EventBus.local_hazard_state_changed.emit(hazard_id, active)
		if active and hazard_id == &"lava":
			AudioManager.play_sfx(&"hit", 0.14)


@rpc("authority", "call_local", "unreliable")
func _trigger_dash_fx_rpc(dash_dir: Vector3) -> void:
	AudioManager.play_player_foley(&"dash", global_position, is_local_owner())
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
	ghost.material_override = null
	var pcol: Color = get_player_color()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(pcol.r, pcol.g, pcol.b, 0.42)
	ghost.material_override = mat
	parent_fx.add_child(ghost)
	ghost.global_position = global_position + Vector3(0.0, 0.85, 0.0)
	ghost.rotation.y = visual_rig.rotation.y if visual_rig != null else aim_yaw
	ghost.rotation.x = 0.25
	var tw := create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.24)
	tw.tween_callback(ghost.queue_free)


func enter_water(surface_y: float, volume: Node = null) -> void:
	if volume != null:
		if not _active_water_volumes.has(volume):
			_active_water_volumes.append(volume)
		_manual_water_override = false
	else:
		_manual_water_override = true
	water_surface_y = surface_y
	_evaluate_water_depths_now()


func exit_water(volume: Node = null) -> void:
	if volume != null:
		_active_water_volumes.erase(volume)
	else:
		_active_water_volumes.clear()
		_manual_water_override = false
	if _active_water_volumes.is_empty() and not _manual_water_override:
		is_in_water = false
		is_swimming = false
		is_submerged = false
	else:
		_evaluate_water_depths_now()


func _evaluate_water_depths_now() -> void:
	var best_sy: float = water_surface_y
	var inside_any: bool = _manual_water_override
	var idx: int = _active_water_volumes.size() - 1
	while idx >= 0:
		var v: Node = _active_water_volumes[idx]
		if not is_instance_valid(v):
			_active_water_volumes.remove_at(idx)
		elif v.has_method(&"get_surface_y"):
			best_sy = float(v.call(&"get_surface_y"))
			inside_any = true
		idx -= 1

	# Fallback espacial para teletransportes/testes dentro de WaterVolumes sem aguardar broadphase
	if not inside_any and is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(&"water_volumes"):
			if node is WaterVolume and (node as WaterVolume).contains_world_point(global_position + Vector3(0.0, 0.35, 0.0)):
				best_sy = (node as WaterVolume).get_surface_y()
				inside_any = true
				break

	if not inside_any:
		is_in_water = false
		is_swimming = false
		is_submerged = false
		return

	water_surface_y = best_sy
	var depth: float = water_surface_y - global_position.y
	is_in_water = depth >= WATER_SHALLOW_DEPTH
	is_swimming = depth >= WATER_SWIM_DEPTH
	var eye_y: float = global_position.y + get_posture_eye_height()
	is_submerged = is_in_water and (eye_y < water_surface_y - 0.04)


func _update_water_state_server(delta: float) -> void:
	_evaluate_water_depths_now()
	if is_submerged and life_state == LifeState.ALIVE:
		oxygen = maxf(0.0, oxygen - OXYGEN_DRAIN_PER_SEC * delta)
		if oxygen <= 0.0:
			apply_hazard_damage(DROWNING_DPS * delta, &"drowning")
	else:
		oxygen = minf(MAX_OXYGEN, oxygen + OXYGEN_REGEN_PER_SEC * delta)


func is_camera_submerged() -> bool:
	if not is_inside_tree():
		return false
	var cam: Camera3D = get_active_camera()
	if cam == null:
		return is_submerged
	var cam_pos: Vector3 = cam.global_position
	for node: Node in get_tree().get_nodes_in_group(&"water_volumes"):
		if node is WaterVolume:
			var wv := node as WaterVolume
			if wv.contains_world_point(cam_pos) and cam_pos.y < wv.get_surface_y() - 0.02:
				return true
	return is_submerged and is_fps_mode() and cam_pos.y < water_surface_y - 0.02


func _update_camera_underwater_state() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var under_now: bool = is_camera_submerged() and life_state != LifeState.DEAD_WAITING_ROUND
	if under_now == _camera_underwater_active:
		return
	_camera_underwater_active = under_now
	AudioManager.set_underwater_filter(under_now)
	_apply_underwater_environment_fog(under_now)


func _apply_underwater_environment_fog(under_now: bool) -> void:
	if not is_inside_tree():
		return
	var env_node := get_tree().root.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if env_node == null or env_node.environment == null:
		return
	var env: Environment = env_node.environment
	if under_now:
		if not _underwater_fog_overridden:
			_saved_fog_enabled = env.fog_enabled
			_saved_fog_color = env.fog_light_color
			_saved_fog_density = env.fog_density
			_underwater_fog_overridden = true
		env.fog_enabled = true
		env.fog_light_color = Color(0.05, 0.28, 0.38)
		env.fog_density = 0.085
	elif _underwater_fog_overridden:
		env.fog_enabled = _saved_fog_enabled
		env.fog_light_color = _saved_fog_color
		env.fog_density = _saved_fog_density
		_underwater_fog_overridden = false


func _get_map_min_floor_y() -> float:
	if not is_inside_tree():
		return 0.0
	if not _active_water_volumes.is_empty() or not get_tree().get_nodes_in_group(&"water_volumes").is_empty():
		return -3.8
	return 0.0
