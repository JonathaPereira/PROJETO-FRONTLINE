class_name EnemyBase
extends CharacterBody3D
## Classe base modular para inimigos (Etapa 4.5 — hit flash, locomoção procedural e WorldHPBar).

const MASK_LOS: int = 1 | 2 # world_static + cover
const HITBOX_LAYER: int = 1 << 8
const TARGET_EVAL_INTERVAL: float = 0.35
const FPS_MELEE_KEEP_DISTANCE: float = 1.65
const FPS_MELEE_MIN_SEPARATION: float = 1.35

@export var enemy_data: EnemyData = null
@export var uses_ranged_attack: bool = false

var max_health: float = 65.0
var health: float = 65.0
var wave_hp_scale: float = 1.0
var wave_damage_scale: float = 1.0
var optional_field_unit: bool = false
var facing_yaw: float = 0.0
var is_slowed: bool = false
var is_burning: bool = false
var is_shocked: bool = false

var _shot_hitbox: Area3D
var _weakpoint: CollisionShape3D
var _exposed_joint: CollisionShape3D
var _armor_plate: CollisionShape3D
var expedition_guard_waiting: bool = false
var _hitbox_body_center: Vector3 = Vector3(0.0, 0.68, 0.0)
var _critical_multiplier: float = 1.65
var _stagger_left: float = 0.0
var _stagger_cooldown: float = 0.0
var _stagger_pose_left: float = 0.0
var _windup_left: float = 0.0
var _windup_target: Node3D
var _attack_aim_point: Vector3

var _slow_multiplier: float = 1.0
var cryo_brittle_left: float = 0.0
var _slow_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_dps: float = 0.0
var _burn_tick_acc: float = 0.0
var _burn_attacker_id: int = 0
var _shock_timer: float = 0.0
var _shock_attacker_id: int = 0
var _thermal_cooldown: float = 0.0
var _reaction_cooldown: float = 0.0
var last_elemental_reaction: StringName = &""
var _current_target: Node3D = null
var _eval_timer: float = 0.0
var _attack_cooldown_left: float = 0.0
var _last_attacker_peer_id: int = 0
var _last_attacker_time: float = -999.0
var _damage_contributors: Dictionary = {} # peer_id -> float
var _is_dead: bool = false
var _approach_waypoint: Vector3 = Vector3.INF
var _approach_goal: Node3D
var _approach_best_distance: float = INF
var _approach_time_without_progress: float = 0.0
var _grid_path: PackedVector3Array = PackedVector3Array()
var _grid_path_index: int = 0

var _base_body_color: Color = Color(0.86, 0.22, 0.20)
var _body_mat_instance: StandardMaterial3D = null
var _hp_bar: WorldHPBar = null
var _prev_health_visual: float = -1.0
var _hit_flash_timer: float = 0.0
var _walk_phase: float = 0.0
var _prev_visual_pos: Vector3 = Vector3.ZERO
var _audio_move_distance: float = 0.0
var _uses_movement_audio: bool = false
var _smoothed_move_speed: float = 0.0
var is_in_water_volume: bool = false
var _water_volumes: Array[Node] = []
var _disp_accum: Vector2 = Vector2.ZERO
var _disp_time: float = 0.0
var _last_disp_speed: float = 0.0
var _is_locomoting: bool = false
var _ext_anim_player: AnimationPlayer = null
var _ext_model_holder: Node3D = null
var _has_external_model: bool = false
var _attack_anim_timer: float = 0.0
var _ext_mesh_materials: Array[StandardMaterial3D] = []
var _ext_base_colors: Array[Color] = []
var _ice_crust_rig: Node3D = null
var _ice_particles: CPUParticles3D = null
var _burn_particles: CPUParticles3D = null
var _shock_rig: Node3D = null
var _shock_arcs: Array[MeshInstance3D] = []
var _shock_sparks: CPUParticles3D = null
var _emerge_timer: float = 0.0
const EMERGE_DURATION: float = 0.28

@onready var nav_agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D")
@onready var visual_root: Node3D = get_node_or_null("VisualRoot")
@onready var body_mesh: MeshInstance3D = get_node_or_null("VisualRoot/BodyMesh")
@onready var server_sync: MultiplayerSynchronizer = get_node_or_null("ServerSync")


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.set_multiplayer_authority(1)
		var config := SceneReplicationConfig.new()
		for prop: NodePath in [
			^".:global_position",
			^".:facing_yaw",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		for prop: NodePath in [
			^".:health",
			^".:max_health",
			^".:is_slowed",
			^".:is_burning",
			^".:is_shocked",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = config


func _ready() -> void:
	_uses_movement_audio = not AudioManager._is_headless()
	floor_max_angle = deg_to_rad(52.0)
	floor_snap_length = 0.50
	safe_margin = 0.015
	if enemy_data != null:
		max_health = roundf(enemy_data.max_health * wave_hp_scale)
		health = max_health
	_prev_health_visual = health
	_prev_visual_pos = global_position
	_walk_phase = randf_range(0.0, TAU)

	if body_mesh != null and body_mesh.material_override is StandardMaterial3D:
		_body_mat_instance = (body_mesh.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		body_mesh.material_override = _body_mat_instance
		_base_body_color = _body_mat_instance.albedo_color

	_eval_timer = randf_range(0.0, TARGET_EVAL_INTERVAL)
	_on_enemy_ready()
	_setup_shot_hitbox()
	if enemy_data != null and visual_root != null and not DisplayServer.get_name().to_lower().contains("headless"):
		_attach_realistic_enemy_model()

	if not DisplayServer.get_name().to_lower().contains("headless"):
		_emerge_timer = EMERGE_DURATION
		_hp_bar = WorldHPBar.new()
		_hp_bar.position = Vector3(0.0, _get_hp_bar_height(), 0.0)
		add_child(_hp_bar)
		_hp_bar.setup(1.35, Color(0.95, 0.25, 0.25))

	_update_visuals(0.0)


func _setup_shot_hitbox() -> void:
	# Separate the locomotion collider (with its navigation clearances) from shot detection.
	var eid: StringName = enemy_data.id if enemy_data != null else &"enemy_horde"
	_shot_hitbox = Area3D.new()
	_shot_hitbox.name = "ShotHitbox"
	_shot_hitbox.collision_layer = HITBOX_LAYER
	_shot_hitbox.collision_mask = 0
	_shot_hitbox.monitoring = false
	_shot_hitbox.monitorable = false
	add_child(_shot_hitbox)
	match eid:
		&"enemy_saboteur":
			_critical_multiplier = 1.60
			_hitbox_body_center = Vector3(0.0, 0.78, 0.06)
			_add_hit_volume(_hitbox_body_center, Vector3(1.18, 0.59, 1.60))
			for side: float in [-1.0, 1.0]:
				_add_hit_volume(Vector3(side * 0.77, 0.66, 0.27), Vector3(0.51, 0.31, 1.08))
			_weakpoint = _add_hit_volume(Vector3(0.0, 1.22, -0.21), Vector3(0.38, 0.34, 0.40))
		&"enemy_leaper":
			_critical_multiplier = 1.65
			_hitbox_body_center = Vector3(0.0, 0.79, 0.05)
			_add_hit_volume(_hitbox_body_center, Vector3(1.08, 0.62, 1.69))
			for side: float in [-1.0, 1.0]:
				_add_hit_volume(Vector3(side * 0.79, 0.65, 0.06), Vector3(0.56, 0.27, 1.16))
			_weakpoint = _add_hit_volume(Vector3(0.0, 1.07, 0.70), Vector3(0.41, 0.29, 0.41))
		&"enemy_shieldbearer":
			_critical_multiplier = 1.85
			_hitbox_body_center = Vector3(0.0, 1.00, 0.04)
			_add_hit_volume(_hitbox_body_center, Vector3(1.47, 0.84, 1.93))
			for side: float in [-1.0, 1.0]:
				_add_hit_volume(Vector3(side * 1.17, 0.87, 0.13), Vector3(0.64, 0.31, 1.30))
			_armor_plate = _add_hit_volume(Vector3(0.0, 1.04, 1.25), Vector3(1.94, 1.12, 0.22))
			_weakpoint = _add_hit_volume(Vector3(0.0, 1.74, 1.17), Vector3(0.58, 0.26, 0.39))
			_exposed_joint = _add_hit_volume(Vector3(0.0, 1.27, -0.95), Vector3(0.54, 0.44, 0.28))
		&"enemy_boss":
			_critical_multiplier = 1.40
			_hitbox_body_center = Vector3(0.0, 2.85, -0.25)
			_add_hit_volume(_hitbox_body_center, Vector3(2.2, 2.75, 1.38))
			for side: float in [-1.0, 1.0]:
				_add_hit_volume(Vector3(side * 0.77, 1.0, 0.10), Vector3(0.70, 2.0, 1.35))
				_add_hit_volume(Vector3(side * 1.16, 3.33, -0.31), Vector3(0.97, 0.88, 0.93))
			_weakpoint = _add_hit_volume(Vector3(0.0, 4.58, -0.56), Vector3(0.59, 0.85, 0.69))
		&"enemy_artillery":
			_critical_multiplier = 1.50
			_hitbox_body_center = Vector3(0.0, 0.77, -0.02)
			_add_hit_volume(_hitbox_body_center, Vector3(0.70, 0.31, 0.26))
			_add_hit_volume(Vector3(0.0, 0.99, 0.15), Vector3(0.18, 0.18, 0.44))
			_weakpoint = _add_hit_volume(Vector3(0.0, 0.96, -0.105), Vector3(0.28, 0.20, 0.22))
		&"enemy_support":
			_critical_multiplier = 1.50
			_hitbox_body_center = Vector3(0.0, 2.10, 0.02)
			_add_hit_volume(_hitbox_body_center, Vector3(0.73, 0.87, 0.76))
			for side: float in [-1.0, 1.0]:
				_add_hit_volume(Vector3(side * 0.76, 1.82, 0.15), Vector3(0.59, 0.51, 0.63))
			_weakpoint = _add_hit_volume(Vector3(0.0, 2.47, -0.09), Vector3(0.37, 0.34, 0.42))
		_:
			var model_scale: float = 1.0
			if eid == &"enemy_runner":
				model_scale = 1.32 / 1.05
			elif eid == &"enemy_brute":
				model_scale = 1.92 / 1.05
				_critical_multiplier = 1.50
			_hitbox_body_center = Vector3(0.0, 0.67, 0.04) * model_scale
			_add_hit_volume(_hitbox_body_center, Vector3(1.13, 0.58, 1.48) * model_scale)
			for side: float in [-1.0, 1.0]:
				_add_hit_volume(Vector3(side * 0.80, 0.61, 0.06) * model_scale, Vector3(0.52, 0.26, 1.07) * model_scale)
			var weak_center := Vector3(0.0, 0.88, 0.63)
			_weakpoint = _add_hit_volume(weak_center * model_scale, Vector3(0.38, 0.30, 0.58) * model_scale)


func _update_movement_audio(distance: float) -> void:
	if health <= 0.0 or enemy_data == null or distance <= 0.001:
		return
	if distance > 1.8:
		_audio_move_distance = 0.0
		return
	_audio_move_distance += distance
	var stride: float = AudioManager.ENEMY_MOVE_SPACING.get(enemy_data.id, 1.4)
	if _audio_move_distance >= stride:
		_audio_move_distance -= stride
		var source: Vector3 = get_shot_body_center() if self is EnemySupport else global_position + Vector3.UP * 0.35
		AudioManager.play_enemy_cue(enemy_data.id, &"move", source)


func _add_hit_volume(center: Vector3, size: Vector3) -> CollisionShape3D:
	var volume := BoxShape3D.new()
	volume.size = size
	var collider := CollisionShape3D.new()
	collider.shape = volume
	collider.position = center
	_shot_hitbox.add_child(collider)
	return collider


func get_shot_body_center() -> Vector3:
	return global_position + _hitbox_body_center.rotated(Vector3.UP, facing_yaw)


func get_weakpoint_position() -> Vector3:
	return global_position + _weakpoint.position.rotated(Vector3.UP, facing_yaw) if _weakpoint != null else global_position


func critical_damage_factor() -> float:
	return _critical_multiplier


func projectile_damage_factor(_incoming_direction: Vector3, _critical: bool, _shape_index: int = -1) -> float:
	return 1.0


func is_weakpoint_open() -> bool:
	return true


func is_weakpoint_shape(shape_index: int) -> bool:
	if _weakpoint == null or shape_index < 0 or not is_weakpoint_open():
		return false
	var volume: Object = _shot_hitbox.shape_owner_get_owner(_shot_hitbox.shape_find_owner(shape_index))
	return volume == _weakpoint or (_exposed_joint != null and volume == _exposed_joint)


func is_armor_shape(shape_index: int) -> bool:
	return _armor_plate != null and shape_index >= 0 and _shot_hitbox.shape_owner_get_owner(
		_shot_hitbox.shape_find_owner(shape_index)) == _armor_plate


func _get_hp_bar_height() -> float:
	if enemy_data == null:
		return 2.15
	match enemy_data.id:
		&"enemy_runner":
			return 1.80
		&"enemy_artillery":
			return 2.55
		&"enemy_support":
			return 2.95
		&"enemy_brute":
			return 3.50
		&"enemy_boss":
			return 5.70
		_:
			return 2.15


func _attach_realistic_enemy_model() -> void:
	if enemy_data == null or visual_root == null:
		return
	var eid: StringName = enemy_data.id
	var inbox_enemy: String = InboxAssetLoader.find_model_override(&"enemies", [String(eid), String(eid).replace("enemy_", "")], false)
	var using_inbox_enemy: bool = not inbox_enemy.is_empty()
	var default_glb: String = "res://assets/models/enemies/%s.glb" % str(eid)
	if eid in [&"enemy_horde", &"enemy_brute", &"enemy_saboteur", &"enemy_leaper", &"enemy_shieldbearer"]:
		default_glb = "res://assets/models/enemies/enemy_runner.glb"
	var glb_path: String = inbox_enemy if using_inbox_enemy else default_glb
	var target_dim := Vector3(1.80, 1.70, 1.80)
	var yaw_offset: float = 0.0
	var y_bottom: float = 0.0
	var class_accent := Color(0.28, 0.30, 0.34)
	var emit_pow: float = 0.0
	var ring_radius: float = 0.78
	if eid == &"enemy_horde":
		target_dim = Vector3(1.90, 1.05, 1.90)
		class_accent = Color(0.18, 0.16, 0.18)
		ring_radius = 0.76
	elif eid == &"enemy_runner":
		target_dim = Vector3(2.48, 1.32, 2.48)
		class_accent = Color(0.26, 0.34, 0.24)
		ring_radius = 0.92
	elif eid == &"enemy_artillery":
		target_dim = Vector3(1.85, 2.05, 1.85)
		class_accent = Color(0.32, 0.20, 0.38)
		ring_radius = 0.85
	elif eid == &"enemy_brute":
		target_dim = Vector3(3.30, 1.92, 3.30)
		class_accent = Color(0.82, 0.34, 0.14)
		ring_radius = 1.38
	elif eid == &"enemy_saboteur":
		target_dim = Vector3(2.39, 1.26, 2.45)
		class_accent = Color(0.52, 0.29, 0.67)
	elif eid == &"enemy_leaper":
		target_dim = Vector3(2.48, 1.36, 2.57)
		class_accent = Color(0.78, 0.15, 0.08)
	elif eid == &"enemy_shieldbearer":
		target_dim = Vector3(3.31, 1.95, 3.26)
		class_accent = Color(0.36, 0.52, 0.59)
	elif eid == &"enemy_support":
		target_dim = Vector3(2.00, 1.65, 2.00)
		y_bottom = 0.85
		class_accent = Color(0.26, 0.34, 0.56)
		ring_radius = 0.95
	elif eid == &"enemy_boss":
		target_dim = Vector3(4.60, 5.10, 4.60)
		class_accent = Color(0.92, 0.16, 0.14)
		ring_radius = 2.25

	var holder := AssetSwapHelper.attach_fitted_model(visual_root, glb_path, target_dim, true, yaw_offset, y_bottom, true, true)
	if holder == null:
		return
	_has_external_model = true
	_ext_model_holder = holder
	# The imported gun animation brings the mechanism back from its bind-pose origin.
	if eid == &"enemy_artillery" and not using_inbox_enemy:
		holder.position.z = 1.02
	if not using_inbox_enemy:
		IndustrialRigBuilder.polish_enemy_pbr(holder, eid, class_accent, emit_pow)
	_collect_ext_materials(holder)
	TacticalEnemyRig.mount(visual_root, eid)
	_create_status_vfx_rigs()
	_ext_anim_player = AssetSwapHelper.find_animation_player(holder)
	AssetSwapHelper.play_best_animation(_ext_anim_player, ["Idle", "Spider_Idle"], true)

	# Anel tático discreto apenas em pesos pesados/Chefes (inimigos comuns sem bambolê neon)
	if eid == &"enemy_boss" or eid == &"enemy_brute":
		var occ_ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = ring_radius * 0.88
		torus.outer_radius = ring_radius
		occ_ring.mesh = torus
		occ_ring.position = Vector3(0.0, 0.04, 0.0)
		var occ_mat := StandardMaterial3D.new()
		occ_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		occ_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		occ_mat.albedo_color = Color(class_accent.r, class_accent.g, class_accent.b, 0.16)
		occ_ring.material_override = occ_mat
		visual_root.add_child(occ_ring)


func _on_enemy_ready() -> void:
	pass


func _process(delta: float) -> void:
	_update_visuals(delta)


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_host() or _is_dead:
		return
	if expedition_guard_waiting:
		velocity = Vector3.ZERO
		return

	_attack_cooldown_left = maxf(0.0, _attack_cooldown_left - delta)
	_thermal_cooldown = maxf(0.0, _thermal_cooldown - delta)
	_reaction_cooldown = maxf(0.0, _reaction_cooldown - delta)
	_stagger_left = maxf(0.0, _stagger_left - delta)
	_stagger_cooldown = maxf(0.0, _stagger_cooldown - delta)
	_tick_attack_windup(delta)
	if _shot_hitbox != null:
		_shot_hitbox.rotation.y = facing_yaw

	cryo_brittle_left = maxf(0.0, cryo_brittle_left - delta)
	if _slow_timer > 0.0:
		_slow_timer -= delta
		if _slow_timer <= 0.0:
			_slow_multiplier = 1.0
			is_slowed = false

	if _shock_timer > 0.0:
		_shock_timer -= delta
		if _shock_timer <= 0.0:
			is_shocked = false

	if _burn_timer > 0.0:
		_burn_timer -= delta
		_burn_tick_acc += delta
		if _burn_tick_acc >= 0.5:
			_burn_tick_acc -= 0.5
			apply_damage(_burn_dps * 0.5, _burn_attacker_id, &"burn")
			if _is_dead:
				return
		if _burn_timer <= 0.0:
			is_burning = false

	_eval_timer -= delta
	if _eval_timer <= 0.0 or not is_instance_valid(_current_target) or not _is_target_valid(_current_target):
		_eval_timer = TARGET_EVAL_INTERVAL
		var previous: Node3D = _current_target
		_current_target = _select_best_target()
		if _current_target != previous:
			_approach_goal = null
			_approach_waypoint = Vector3.INF
		_update_navigation_target()

	if _tick_special_motion(delta) or not is_instance_valid(_current_target):
		return

	var target_pos: Vector3 = _current_target.global_position
	var stop_range: float = _get_effective_attack_range(_current_target)
	var dist_to_target: float = Vector2(global_position.x - target_pos.x, global_position.z - target_pos.z).length()
	var can_attack_now: bool = dist_to_target <= stop_range and _allows_attack(dist_to_target)
	if uses_ranged_attack and can_attack_now:
		can_attack_now = _has_line_of_sight(_current_target)
	elif not uses_ranged_attack and can_attack_now:
		can_attack_now = absf(global_position.y - target_pos.y) <= 2.0

	if not uses_ranged_attack and _current_target is PlayerSoldier and dist_to_target < FPS_MELEE_MIN_SEPARATION and dist_to_target > 0.05:
		var push_away := Vector3(global_position.x - target_pos.x, 0.0, global_position.z - target_pos.z).normalized()
		velocity.x = push_away.x * 3.8
		velocity.z = push_away.z * 3.8
		velocity.y = -0.5 if is_on_floor() else maxf(velocity.y - 28.0 * delta, -24.0)
		move_and_slide()
		if global_position.y < 0.0:
			global_position.y = 0.0
		var face_p: Vector3 = target_pos - global_position
		face_p.y = 0.0
		if face_p.length_squared() > 0.01:
			facing_yaw = atan2(face_p.x, face_p.z)
		if _attack_cooldown_left <= 0.0 and can_attack_now:
			_begin_attack(_current_target)
		return

	if can_attack_now:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y = maxf(velocity.y - 28.0 * delta, -24.0)
		else:
			velocity.y = -0.5
		move_and_slide()
		if global_position.y < 0.0:
			global_position.y = 0.0
		var look_dir: Vector3 = target_pos - global_position
		look_dir.y = 0.0
		if look_dir.length_squared() > 0.01:
			facing_yaw = atan2(look_dir.x, look_dir.z)
		if _attack_cooldown_left <= 0.0:
			_begin_attack(_current_target)
		return

	_update_approach_progress(delta)
	var next_point: Vector3 = _get_next_move_point(target_pos)
	var move_dir: Vector3 = next_point - global_position
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.001:
		move_dir = move_dir.normalized()
		var base_speed: float = enemy_data.move_speed if enemy_data != null else 5.2
		var map_mult: float = 1.0
		var mw := get_tree().get_first_node_in_group(&"match_world")
		if mw != null and mw.get("map_root") != null:
			map_mult = float(mw.map_root.enemy_speed_multiplier)
		var slow_factor: float = _slow_multiplier if is_slowed else 1.0
		if is_shocked:
			slow_factor *= 0.80
		if is_in_water_volume:
			slow_factor *= 0.85 if is_in_group(&"boss") else 0.68
		var spd: float = base_speed * map_mult * slow_factor * (0.42 if _stagger_left > 0.0 else 1.0)
		velocity.x = move_dir.x * spd
		velocity.z = move_dir.z * spd
		facing_yaw = atan2(move_dir.x, move_dir.z)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	if not is_on_floor():
		velocity.y = maxf(velocity.y - 28.0 * delta, -24.0)
	else:
		velocity.y = -0.5
	move_and_slide()
	var floor_min_y: float = -3.8 if (is_in_water_volume or _map_has_water_volumes()) else 0.0
	if global_position.y < floor_min_y:
		global_position.y = floor_min_y


func enter_water(_surface_y: float, volume: Node = null) -> void:
	if volume != null and not _water_volumes.has(volume):
		_water_volumes.append(volume)
	is_in_water_volume = true


func exit_water(volume: Node = null) -> void:
	if volume != null:
		_water_volumes.erase(volume)
	else:
		_water_volumes.clear()
	is_in_water_volume = not _water_volumes.is_empty()


func _map_has_water_volumes() -> bool:
	return is_inside_tree() and not get_tree().get_nodes_in_group(&"water_volumes").is_empty()


func _tick_special_motion(_delta: float) -> bool:
	return false


func apply_slow(speed_multiplier: float, duration: float, cryogenic: bool = false, attacker_peer_id: int = 0) -> void:
	if not NetworkManager.is_host() or _is_dead:
		return
	if cryogenic:
		cryo_brittle_left = maxf(cryo_brittle_left, duration)
	var min_mult: float = 0.25
	if enemy_data != null:
		if enemy_data.id == &"enemy_boss":
			min_mult = 0.72
		elif enemy_data.id == &"enemy_brute":
			min_mult = 0.60
	_slow_multiplier = clampf(speed_multiplier, min_mult, 1.0)
	_slow_timer = maxf(_slow_timer, duration)
	is_slowed = true
	if cryogenic:
		_try_trigger_elemental_reaction(3, attacker_peer_id)


func apply_burn(dps: float, duration: float, attacker_peer_id: int = 0) -> void:
	if not NetworkManager.is_host() or _is_dead:
		return
	_burn_dps = maxf(_burn_dps, dps)
	_burn_timer = maxf(_burn_timer, duration)
	if attacker_peer_id > 0:
		_burn_attacker_id = attacker_peer_id
	is_burning = true
	_try_trigger_elemental_reaction(1, attacker_peer_id)


func apply_shock(duration: float, attacker_peer_id: int = 0) -> void:
	if not NetworkManager.is_host() or _is_dead:
		return
	_shock_timer = maxf(_shock_timer, duration)
	if attacker_peer_id > 0:
		_shock_attacker_id = attacker_peer_id
	is_shocked = true
	_try_trigger_elemental_reaction(2, attacker_peer_id)


func _try_trigger_elemental_reaction(incoming_elem: int, attacker_peer_id: int) -> StringName:
	if not NetworkManager.is_host() or _is_dead or _reaction_cooldown > 0.0:
		return &""
	var reaction: StringName = &""
	if (incoming_elem == 1 and is_slowed) or (incoming_elem == 3 and is_burning):
		reaction = ElementalReactionVFX.REACTION_THERMAL_SHOCK
	elif (incoming_elem == 1 and is_shocked) or (incoming_elem == 2 and is_burning):
		reaction = ElementalReactionVFX.REACTION_OVERLOAD
	elif (incoming_elem == 2 and is_slowed) or (incoming_elem == 3 and is_shocked):
		reaction = ElementalReactionVFX.REACTION_VOLTAIC_SHATTER
	if reaction.is_empty():
		return &""

	_reaction_cooldown = 1.15
	last_elemental_reaction = reaction
	var peer: int = attacker_peer_id if attacker_peer_id > 0 else (_last_attacker_peer_id if _last_attacker_peer_id > 0 else 1)
	var origin: Vector3 = global_position
	var mw := get_tree().get_first_node_in_group(&"match_world")
	var chain_pts := PackedVector3Array()

	match reaction:
		ElementalReactionVFX.REACTION_THERMAL_SHOCK:
			if mw != null and mw.has_method("spawn_floating_text_server"):
				mw.call("spawn_floating_text_server", origin + Vector3.UP * 2.1, "CHOQUE TÉRMICO!", Color(1.0, 0.56, 0.22))
			for node: Node in get_tree().get_nodes_in_group(&"enemies").duplicate():
				var e := node as EnemyBase
				if e == null or not is_instance_valid(e) or e._is_dead:
					continue
				if Vector2(e.global_position.x - origin.x, e.global_position.z - origin.z).length() <= 4.8:
					e.apply_damage(68.0, peer, &"weapon", false, false)
		ElementalReactionVFX.REACTION_OVERLOAD:
			if mw != null and mw.has_method("spawn_floating_text_server"):
				mw.call("spawn_floating_text_server", origin + Vector3.UP * 2.1, "SOBRECARGA!", Color(1.0, 0.36, 0.14))
			for node: Node in get_tree().get_nodes_in_group(&"enemies").duplicate():
				var e := node as EnemyBase
				if e == null or not is_instance_valid(e) or e._is_dead:
					continue
				var diff := Vector3(e.global_position.x - origin.x, 0.0, e.global_position.z - origin.z)
				var dist: float = diff.length()
				if dist <= 5.2:
					if dist > 0.05 and not (e is EnemyBoss):
						e.global_position += (diff / dist) * clampf(1.8 - dist * 0.25, 0.35, 1.65)
					e.apply_damage(60.0, peer, &"weapon", false, false)
		ElementalReactionVFX.REACTION_VOLTAIC_SHATTER:
			if mw != null and mw.has_method("spawn_floating_text_server"):
				mw.call("spawn_floating_text_server", origin + Vector3.UP * 2.1, "ESTILHAÇO VOLTAICO!", Color(0.36, 0.94, 1.0))
			var candidates: Array[Dictionary] = []
			for node: Node in get_tree().get_nodes_in_group(&"enemies").duplicate():
				var e := node as EnemyBase
				if e == null or not is_instance_valid(e) or e._is_dead or e == self:
					continue
				var d: float = Vector2(e.global_position.x - origin.x, e.global_position.z - origin.z).length()
				if d <= 7.5:
					candidates.append({"enemy": e, "dist": d})
			candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
			var max_chains: int = mini(3, candidates.size())
			for idx: int in range(max_chains):
				var target_e := candidates[idx]["enemy"] as EnemyBase
				if target_e != null and is_instance_valid(target_e) and not target_e._is_dead:
					chain_pts.append(target_e.global_position)
					target_e._shock_timer = maxf(target_e._shock_timer, 2.5)
					target_e.is_shocked = true
					target_e.apply_damage(52.0, peer, &"weapon", false, false)
			apply_damage(38.0, peer, &"weapon", false, false)

	if is_inside_tree():
		_spawn_reaction_vfx_rpc.rpc(reaction, origin, chain_pts)
	return reaction


@rpc("authority", "call_local", "unreliable")
func _spawn_reaction_vfx_rpc(p_reaction_id: StringName, origin: Vector3, chain_targets: PackedVector3Array) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var mw := get_tree().get_first_node_in_group(&"match_world")
	var parent_fx: Node = mw.effects_container if (mw != null and mw.get("effects_container") != null) else get_parent()
	if parent_fx == null:
		return
	var vfx := ElementalReactionVFX.new()
	parent_fx.add_child(vfx)
	vfx.setup(origin, p_reaction_id, 4.8, chain_targets)
	AudioManager.play_explosion_at(origin, 3.2)


func apply_damage(amount: float, attacker_peer_id: int = 0, source_type: StringName = &"weapon", is_critical: bool = false, direct_impact: bool = false, feedback: StringName = &"") -> void:
	if not NetworkManager.is_host() or _is_dead or amount <= 0.0:
		return

	var final_amount: float = amount * (1.15 if is_shocked else 1.0)
	if is_critical:
		var crit_bonus: float = 1.0
		if attacker_peer_id > 0:
			var mw_crit := get_tree().get_first_node_in_group(&"match_world")
			if mw_crit != null and mw_crit.roguelike_manager != null:
				crit_bonus = mw_crit.roguelike_manager.get_player_stat(attacker_peer_id, &"weapon", &"crit_mult", 1.0)
		final_amount *= critical_damage_factor() * crit_bonus
	var dealt: float = minf(health, final_amount)
	health = maxf(0.0, health - dealt)
	if direct_impact and health > 0.0:
		_try_stagger()

	if attacker_peer_id > 0:
		_damage_contributors[attacker_peer_id] = float(_damage_contributors.get(attacker_peer_id, 0.0)) + dealt
		_last_attacker_peer_id = attacker_peer_id
		_last_attacker_time = Time.get_ticks_msec() * 0.001

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("on_damage_dealt"):
		match_world.call("on_damage_dealt", attacker_peer_id, dealt, source_type, is_critical)
		var display_kind: StringName = &"shot" if direct_impact else feedback
		if dealt > 0.0 and not display_kind.is_empty():
			match_world.show_enemy_damage_server(attacker_peer_id,
				global_position + Vector3.UP * (_get_hp_bar_height() + 0.20), dealt, display_kind, is_critical)

	# Sinergia Lendária: Choque Térmico (alvo congelado ou incendiado recebe explosão térmica)
	if (
		health > 0.0
		and _thermal_cooldown <= 0.0
		and (is_slowed or is_burning)
		and attacker_peer_id > 0
		and source_type in [&"weapon", &"turret"]
		and match_world != null
		and match_world.has_method("try_trigger_thermal_shock")
	):
		if bool(match_world.call("try_trigger_thermal_shock", global_position, attacker_peer_id)):
			_thermal_cooldown = 1.25

	if health <= 0.0:
		_is_dead = true
		if match_world != null:
			if is_shocked and match_world.has_method("try_trigger_arc_overload"):
				var arc_peer: int = _shock_attacker_id if _shock_attacker_id > 0 else attacker_peer_id
				match_world.call("try_trigger_arc_overload", global_position, arc_peer)
			if source_type == &"weapon" and attacker_peer_id > 0 and match_world.has_method("try_trigger_volatile_kill"):
				match_world.call("try_trigger_volatile_kill", global_position, attacker_peer_id)
			if match_world.has_method("on_enemy_killed"):
				match_world.call("on_enemy_killed", self, attacker_peer_id, _damage_contributors, source_type, is_critical)
		queue_free()


func _try_stagger() -> void:
	if _stagger_cooldown > 0.0 or self is EnemyBrute or self is EnemyBoss or self is EnemyShieldbearer:
		return
	_stagger_left = 0.11
	_stagger_cooldown = 0.54
	if is_inside_tree() and NetworkManager.is_network_session_active:
		_stagger_pose_rpc.rpc()
	else:
		_stagger_pose_rpc()


@rpc("authority", "call_local", "unreliable")
func _stagger_pose_rpc() -> void:
	_stagger_pose_left = 0.11


func rally_toward_core(core: CoreMachine) -> void:
	if not NetworkManager.is_host() or _is_dead or optional_field_unit or not is_instance_valid(core):
		return
	if is_instance_valid(_current_target) and _current_target is PlayerSoldier:
		if _is_target_valid(_current_target) and global_position.distance_squared_to(_current_target.global_position) < 10.0 * 10.0:
			return
	_current_target = core
	_approach_goal = core
	_approach_waypoint = Vector3.INF
	_eval_timer = 3.8
	_update_navigation_target()


func _select_best_target() -> Node3D:
	var best_target: Node3D = null
	var best_score: float = -999999.0

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	var core_node := match_world.get_node_or_null("CoreMachine") as CoreMachine if match_world != null else null
	if core_node != null and core_node.operations_enabled and core_node.core_state != CoreMachine.CoreState.DESTROYED:
		var base_core: float = enemy_data.priority_core if enemy_data != null else 1.0
		var core_score: float = _score_candidate(core_node, base_core, false)
		if core_score > best_score:
			best_score = core_score
			best_target = core_node

	var now_s: float = Time.get_ticks_msec() * 0.001
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var player := node as PlayerSoldier
		if player == null or player.life_state != PlayerSoldier.LifeState.ALIVE:
			continue
		var base_p: float = enemy_data.priority_player if enemy_data != null else 0.95
		var is_recent_threat: bool = (player.peer_id == _last_attacker_peer_id and (now_s - _last_attacker_time) < 4.5)
		var p_score: float = _score_candidate(player, base_p, is_recent_threat)
		if p_score > best_score:
			best_score = p_score
			best_target = player

	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var structure := node as DefenseStructure
		if structure == null or structure.health <= 0.0:
			continue
		var base_s: float = 0.8
		if structure is DefenseBarrier:
			base_s = enemy_data.priority_barrier if enemy_data != null else 0.7
		else:
			base_s = enemy_data.priority_turret if enemy_data != null else 0.85
		var s_score: float = _score_candidate(structure, base_s, false)
		if s_score > best_score:
			best_score = s_score
			best_target = structure

	return best_target


func _score_candidate(candidate: Node3D, base_priority: float, recent_threat: bool) -> float:
	var dist: float = global_position.distance_to(candidate.global_position)
	var dist_term: float = 18.0 / (dist + 4.0)
	var los_bonus: float = 0.55 if _has_line_of_sight(candidate) else 0.0
	var threat_bonus: float = 0.65 if recent_threat else 0.0
	return base_priority + dist_term + los_bonus + threat_bonus


func _has_line_of_sight(target: Node3D) -> bool:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from_pos: Vector3 = global_position + Vector3(0.0, 0.9, 0.0)
	var to_pos: Vector3 = target.global_position + Vector3(0.0, 0.9, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, MASK_LOS)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	if target is CollisionObject3D:
		query.exclude = [(target as CollisionObject3D).get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()


func _is_target_valid(target: Node3D) -> bool:
	if target is CoreMachine:
		return target.operations_enabled and target.core_state != CoreMachine.CoreState.DESTROYED
	if target is PlayerSoldier:
		return (target as PlayerSoldier).life_state == PlayerSoldier.LifeState.ALIVE
	if target is DefenseStructure:
		return (target as DefenseStructure).health > 0.0
	return false


func _get_effective_attack_range(target: Node3D) -> float:
	var base_range: float = enemy_data.attack_range if enemy_data != null else 2.2
	if uses_ranged_attack:
		return base_range
	if target is CoreMachine:
		return base_range + 2.2
	if target is DefenseStructure:
		return base_range + 1.2
	if target is PlayerSoldier:
		return maxf(base_range, FPS_MELEE_KEEP_DISTANCE)
	return base_range


func apply_wave_scaling(hp_mult: float, dmg_mult: float) -> void:
	wave_hp_scale = maxf(0.5, hp_mult)
	wave_damage_scale = maxf(0.5, dmg_mult)
	if is_inside_tree() and enemy_data != null:
		max_health = roundf(enemy_data.max_health * wave_hp_scale)
		health = max_health
		_prev_health_visual = health


func _begin_attack(target: Node3D) -> void:
	if _windup_left > 0.0 or _stagger_left > 0.0:
		return
	_windup_target = target
	_windup_left = _get_attack_windup(target)
	_attack_aim_point = target.global_position + Vector3.UP * 0.85
	var center: Vector3 = target.global_position if uses_ranged_attack else global_position
	var ground := PhysicsRayQueryParameters3D.create(center + Vector3.UP * 0.35, center + Vector3.DOWN * 4.0, MASK_LOS)
	var surface: Dictionary = get_world_3d().direct_space_state.intersect_ray(ground)
	var radius: float = 0.93 if uses_ranged_attack else _get_effective_attack_range(target)
	_warn_attack(surface.get("position", center), radius, _windup_left, _get_attack_warning_color(target))


func _get_attack_windup(_target: Node3D) -> float:
	return 0.62 if uses_ranged_attack else 0.34


func _get_attack_warning_color(_target: Node3D) -> Color:
	return Color(1.0, 0.56, 0.22) if uses_ranged_attack else Color(1.0, 0.26, 0.17)


func _warn_attack(center: Vector3, radius: float, duration: float, tint: Color) -> void:
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world != null:
		var eid: StringName = enemy_data.id if enemy_data != null else &""
		world._spawn_telegraph_vfx_rpc.rpc(center, radius, duration, tint, eid, get_shot_body_center())


func _tick_attack_windup(delta: float) -> void:
	if _windup_left <= 0.0:
		return
	_windup_left -= delta
	if _windup_left > 0.0:
		return
	var target: Node3D = _windup_target
	_windup_target = null
	_attack_cooldown_left = 0.28
	if not is_instance_valid(target) or not _is_target_valid(target):
		return
	if not uses_ranged_attack:
		var offset: Vector3 = target.global_position - global_position
		if Vector2(offset.x, offset.z).length() > _get_effective_attack_range(target) or absf(offset.y) > 2.0:
			return
	_perform_attack(target)


func _perform_attack(target: Node3D) -> void:
	var dmg: float = (enemy_data.attack_damage if enemy_data != null else 12.0) * wave_damage_scale
	if target is CoreMachine or target is DefenseStructure:
		var mult: float = enemy_data.structure_damage_multiplier if enemy_data != null else 1.0
		dmg *= mult

	if uses_ranged_attack:
		var origin: Vector3 = global_position + Vector3(0.0, 1.05, 0.0)
		var dir: Vector3 = (_attack_aim_point - origin).normalized()
		origin += dir * 0.9
		var match_world := get_tree().get_first_node_in_group(&"match_world")
		if match_world != null and match_world.has_method("spawn_projectile_server"):
			match_world.call(
				"spawn_projectile_server",
				origin,
				dir,
				34.0,
				dmg,
				(enemy_data.attack_range if enemy_data != null else 17.5) + 4.0,
				false,
				0,
				&"enemy",
				0.0,
				0,
				&"enemy_plasma"
			)
	elif target.has_method("apply_damage"):
		if target is PlayerSoldier:
			(target as PlayerSoldier).apply_damage(dmg, 0, &"enemy", global_position)
		else:
			target.call("apply_damage", dmg, 0, &"enemy")

	_trigger_attack_anim_rpc.rpc()
	_attack_cooldown_left = enemy_data.attack_cooldown if enemy_data != null else 1.1


@rpc("authority", "call_local", "unreliable")
func _trigger_attack_anim_rpc(cue_override: StringName = &"", cue_position: Vector3 = Vector3.INF) -> void:
	_attack_anim_timer = 0.45
	if cue_override != &"":
		AudioManager.play_cinematic_cue(cue_override, cue_position)
	elif enemy_data != null:
		AudioManager.play_enemy_cue(enemy_data.id, &"strike", get_shot_body_center())


func _allows_attack(_distance: float) -> bool:
	return true


func approach_side() -> int:
	var suffix: String = String(name).get_slice("_", 1)
	return posmod(suffix.to_int(), 3) - 1


func _choose_approach(destination: Vector3, arena: OutpostAlphaMap) -> Vector3:
	if arena == null or not (self is EnemyHorde or self is EnemyRunner or self is EnemySaboteur or self is EnemyLeaper):
		return Vector3.INF
	var side: int = approach_side()
	var offset: Vector3 = destination - global_position
	var flat := Vector3(offset.x, 0.0, offset.z)
	if side == 0 or flat.length() < 15.0:
		return Vector3.INF
	var lane_candidates: Array[Vector3] = []
	for deck: Dictionary in arena.elevated_decks:
		var center: Vector3 = deck["center"]
		lane_candidates.append(center)
	for bridge: Dictionary in arena.skybridges:
		lane_candidates.append(Vector3(bridge["x"], bridge["deck_height"], (float(bridge["z_start"]) + float(bridge["z_end"])) * 0.5))
	var lateral := flat.normalized().cross(Vector3.UP)
	var selected: Vector3 = Vector3.INF
	var detour: float = INF
	for waypoint: Vector3 in lane_candidates:
		if (waypoint - global_position).dot(lateral) * side < 1.5:
			continue
		var length: float = global_position.distance_to(waypoint) + waypoint.distance_to(destination)
		if length < detour and length < flat.length() * 1.45:
			selected = waypoint
			detour = length
	if selected.is_finite():
		return selected
	return global_position.lerp(destination, 0.56) + lateral * float(side) * 6.0


func _update_approach_progress(delta: float) -> void:
	if not _approach_waypoint.is_finite():
		return
	var distance: float = global_position.distance_to(_approach_waypoint)
	_approach_time_without_progress += delta
	if distance < _approach_best_distance - 0.18:
		_approach_best_distance = distance
		_approach_time_without_progress = 0.0
	if distance < 1.65 or _approach_time_without_progress > 2.1:
		_approach_waypoint = Vector3.INF
		_update_navigation_target()


func _navigation_goal(target: Node3D) -> Vector3:
	return target.global_position


func _update_navigation_target() -> void:
	if not is_instance_valid(_current_target):
		return
	var destination: Vector3 = _navigation_goal(_current_target)
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if _approach_goal != _current_target:
		_approach_goal = _current_target
		_approach_waypoint = _choose_approach(destination, world.map_root if world != null else null)
		_approach_best_distance = INF
		_approach_time_without_progress = 0.0
		if _approach_waypoint.is_finite() and nav_agent != null:
			var nav_map: RID = nav_agent.get_navigation_map()
			if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
				var nearest: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, _approach_waypoint)
				var path: PackedVector3Array = NavigationServer3D.map_get_path(nav_map, global_position, nearest, true)
				if not path.is_empty() and nearest.distance_to(_approach_waypoint) < 3.0 and path[-1].distance_to(nearest) < 1.2:
					_approach_waypoint = nearest
				else:
					_approach_waypoint = Vector3.INF
	if _approach_waypoint.is_finite():
		destination = _approach_waypoint
	if nav_agent != null:
		nav_agent.target_position = destination
	if world != null:
		var validator := world.get_node_or_null("MatchSystems/NavigationValidator") as NavigationValidator
		if validator != null:
			_grid_path = validator.get_grid_path(global_position, destination)
			_grid_path_index = 0


func _get_next_move_point(target_pos: Vector3) -> Vector3:
	if nav_agent != null and not nav_agent.is_navigation_finished():
		var nav_next: Vector3 = nav_agent.get_next_path_position()
		if Vector2(nav_next.x - global_position.x, nav_next.z - global_position.z).length() > 0.15:
			return nav_next

	while _grid_path_index < _grid_path.size():
		var wp: Vector3 = _grid_path[_grid_path_index]
		if Vector2(wp.x - global_position.x, wp.z - global_position.z).length() < 1.1:
			_grid_path_index += 1
		else:
			return wp

	return _navigation_goal(_current_target) if is_instance_valid(_current_target) else target_pos


func _update_visuals(delta: float) -> void:
	if health < _prev_health_visual:
		_hit_flash_timer = 0.09
	_prev_health_visual = health
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)

	var moved_vec := Vector2(global_position.x - _prev_visual_pos.x, global_position.z - _prev_visual_pos.z)
	_prev_visual_pos = global_position
	if _uses_movement_audio:
		_update_movement_audio(moved_vec.length())
	var raw_speed: float = 0.0
	if NetworkManager.is_host():
		raw_speed = Vector2(velocity.x, velocity.z).length()
	else:
		_disp_accum += moved_vec
		_disp_time += maxf(0.0, delta)
		if _disp_time >= 0.05:
			_last_disp_speed = _disp_accum.length() / _disp_time
			_disp_accum = Vector2.ZERO
			_disp_time = 0.0
		raw_speed = _last_disp_speed

	if delta > 0.0:
		_smoothed_move_speed = lerpf(_smoothed_move_speed, raw_speed, minf(1.0, delta * 10.0))
	else:
		_smoothed_move_speed = raw_speed

	if _smoothed_move_speed > 0.60:
		_is_locomoting = true
	elif _smoothed_move_speed < 0.22:
		_is_locomoting = false

	if visual_root != null:
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, facing_yaw, minf(1.0, delta * 14.0))
		if _attack_anim_timer > 0.0:
			_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
		if _has_external_model and _ext_anim_player != null:
			visual_root.position.y = 0.0
			visual_root.rotation.z = 0.0
			var spd_anim: float = 0.45 if is_slowed else 1.0
			if _attack_anim_timer > 0.0:
				AssetSwapHelper.play_best_animation(_ext_anim_player, ["Attack", "Shoot", "Punch", "Spider_Attack"], false, 0.12, spd_anim)
			elif _is_locomoting:
				AssetSwapHelper.play_best_animation(_ext_anim_player, ["Run", "Walk", "Spider_Walk"], true, 0.18, spd_anim)
			else:
				AssetSwapHelper.play_best_animation(_ext_anim_player, ["Idle", "Spider_Idle"], true, 0.20, spd_anim)
		else:
			if _is_locomoting:
				_walk_phase += delta * (11.0 if not is_slowed else 6.0)
				visual_root.position.y = absf(sin(_walk_phase)) * 0.10
				visual_root.rotation.z = sin(_walk_phase) * 0.07
			else:
				visual_root.position.y = lerpf(visual_root.position.y, 0.0, minf(1.0, delta * 10.0))
				visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, minf(1.0, delta * 10.0))

	if _body_mat_instance != null:
		if _hit_flash_timer > 0.0:
			_body_mat_instance.albedo_color = Color(1.0, 0.95, 0.92)
			_body_mat_instance.emission_enabled = true
			_body_mat_instance.emission = Color(1.0, 0.85, 0.80)
			_body_mat_instance.emission_energy_multiplier = 2.0
		elif is_shocked:
			_body_mat_instance.albedo_color = _base_body_color.lerp(Color(0.35, 0.92, 1.0), 0.50)
			_body_mat_instance.emission_enabled = true
			_body_mat_instance.emission = Color(0.30, 0.85, 1.0)
			_body_mat_instance.emission_energy_multiplier = 1.1
		elif is_burning:
			_body_mat_instance.albedo_color = _base_body_color.lerp(Color(1.0, 0.42, 0.12), 0.55)
			_body_mat_instance.emission_enabled = true
			_body_mat_instance.emission = Color(1.0, 0.35, 0.08)
			_body_mat_instance.emission_energy_multiplier = 0.95
		else:
			_body_mat_instance.emission_enabled = false
			_body_mat_instance.albedo_color = _base_body_color.lerp(Color(0.32, 0.88, 1.0), 0.65) if is_slowed else _base_body_color

	if _shot_hitbox != null:
		_shot_hitbox.rotation.y = facing_yaw
	_stagger_pose_left = maxf(0.0, _stagger_pose_left - delta)
	if visual_root != null:
		visual_root.rotation.x = -0.13 * sin(PI * _stagger_pose_left / 0.11)
		if _emerge_timer > 0.0:
			_emerge_timer = maxf(0.0, _emerge_timer - delta)
			var et: float = 1.0 - (_emerge_timer / EMERGE_DURATION)
			var ease_t: float = 1.0 - pow(1.0 - et, 3.0)
			visual_root.scale = Vector3.ONE * lerpf(0.28, 1.0, ease_t)
			visual_root.position.y -= (1.0 - ease_t) * 0.55
		elif visual_root.scale != Vector3.ONE:
			visual_root.scale = Vector3.ONE

	_update_status_vfx_visuals(delta)

	if _hp_bar != null:
		_hp_bar.update_ratio(health / maxf(1.0, max_health), false)


func _collect_ext_materials(root: Node) -> void:
	_ext_mesh_materials.clear()
	_ext_base_colors.clear()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var surf_count: int = mi.mesh.get_surface_count() if mi.mesh != null else 1
			for s_idx: int in range(maxi(1, surf_count)):
				var mat: Material = mi.get_active_material(s_idx)
				if mat is StandardMaterial3D:
					var std := mat as StandardMaterial3D
					if not _ext_mesh_materials.has(std):
						_ext_mesh_materials.append(std)
						_ext_base_colors.append(std.albedo_color)
		for child: Node in cur.get_children():
			stack.append(child)


func _create_status_vfx_rigs() -> void:
	if visual_root == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var h_scale: float = clampf(_get_hp_bar_height() / 2.15, 0.75, 2.3)

	# 1. Rig de Cristais e Flocos de Gelo quando congelado/desacelerado
	_ice_crust_rig = Node3D.new()
	_ice_crust_rig.name = "IceCrustVFX"
	_ice_crust_rig.visible = false
	visual_root.add_child(_ice_crust_rig)

	var ice_mat := StandardMaterial3D.new()
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.albedo_color = Color(0.58, 0.94, 1.0, 0.84)
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.24, 0.86, 1.0)
	ice_mat.emission_energy_multiplier = 1.65
	ice_mat.roughness = 0.14
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.26 * h_scale, 0.75 * h_scale, 0.26 * h_scale)
	for i: int in range(6):
		var ang: float = TAU * float(i) / 6.0
		var sh := MeshInstance3D.new()
		sh.mesh = shard_mesh
		sh.material_override = ice_mat
		sh.position = Vector3(cos(ang) * 0.56 * h_scale, 0.35 * h_scale, sin(ang) * 0.56 * h_scale)
		sh.rotation = Vector3(0.28, ang, -0.22)
		_ice_crust_rig.add_child(sh)

	_ice_particles = CPUParticles3D.new()
	_ice_particles.position = Vector3(0.0, 1.05 * h_scale, 0.0)
	_ice_particles.amount = 10
	_ice_particles.lifetime = 0.75
	_ice_particles.emitting = false
	_ice_particles.direction = Vector3(0.0, 1.0, 0.0)
	_ice_particles.spread = 80.0
	_ice_particles.initial_velocity_min = 0.6
	_ice_particles.initial_velocity_max = 1.6
	_ice_particles.gravity = Vector3(0.0, -3.5, 0.0)
	var ice_cube := BoxMesh.new()
	ice_cube.size = Vector3(0.11, 0.11, 0.11) * clampf(h_scale, 0.85, 1.5)
	var ic_mat := StandardMaterial3D.new()
	ic_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ic_mat.albedo_color = Color(0.75, 0.97, 1.0, 0.90)
	ice_cube.material = ic_mat
	_ice_particles.mesh = ice_cube
	visual_root.add_child(_ice_particles)

	# 2. Particulas de Chamas quando incendiado
	_burn_particles = CPUParticles3D.new()
	_burn_particles.position = Vector3(0.0, 0.8 * h_scale, 0.0)
	_burn_particles.amount = 12
	_burn_particles.lifetime = 0.65
	_burn_particles.emitting = false
	_burn_particles.direction = Vector3(0.0, 1.0, 0.0)
	_burn_particles.spread = 42.0
	_burn_particles.initial_velocity_min = 1.4
	_burn_particles.initial_velocity_max = 3.2
	_burn_particles.gravity = Vector3(0.0, 1.5, 0.0)
	var flame_box := BoxMesh.new()
	flame_box.size = Vector3(0.14, 0.18, 0.14) * clampf(h_scale, 0.85, 1.5)
	var fl_mat := StandardMaterial3D.new()
	fl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl_mat.albedo_color = Color(1.0, 0.42, 0.10, 0.92)
	flame_box.material = fl_mat
	_burn_particles.mesh = flame_box
	visual_root.add_child(_burn_particles)

	# 3. Rig de Arcos Eletricos quando em Choque
	_shock_rig = Node3D.new()
	_shock_rig.name = "ShockArcsVFX"
	_shock_rig.position = Vector3(0.0, 0.9 * h_scale, 0.0)
	_shock_rig.visible = false
	visual_root.add_child(_shock_rig)

	var arc_mat := StandardMaterial3D.new()
	arc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arc_mat.albedo_color = Color(0.45, 0.96, 1.6, 0.95)
	var arc_box := BoxMesh.new()
	arc_box.size = Vector3(0.05, 0.05, 1.15 * h_scale)
	for _a: int in range(3):
		var arc := MeshInstance3D.new()
		arc.mesh = arc_box
		arc.material_override = arc_mat
		_shock_rig.add_child(arc)
		_shock_arcs.append(arc)

	_shock_sparks = CPUParticles3D.new()
	_shock_sparks.position = Vector3(0.0, 0.9 * h_scale, 0.0)
	_shock_sparks.amount = 10
	_shock_sparks.lifetime = 0.35
	_shock_sparks.emitting = false
	_shock_sparks.direction = Vector3(0.0, 1.0, 0.0)
	_shock_sparks.spread = 160.0
	_shock_sparks.initial_velocity_min = 2.5
	_shock_sparks.initial_velocity_max = 5.5
	var sp_box := BoxMesh.new()
	sp_box.size = Vector3(0.08, 0.08, 0.16)
	sp_box.material = arc_mat
	_shock_sparks.mesh = sp_box
	visual_root.add_child(_shock_sparks)


func _update_status_vfx_visuals(delta: float) -> void:
	for i: int in range(_ext_mesh_materials.size()):
		var mat: StandardMaterial3D = _ext_mesh_materials[i]
		var base_col: Color = _ext_base_colors[i]
		if _hit_flash_timer > 0.0:
			mat.albedo_color = base_col.lerp(Color(1.0, 0.96, 0.92), 0.75)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.90, 0.85)
			mat.emission_energy_multiplier = 2.2
		elif is_shocked:
			mat.albedo_color = base_col.lerp(Color(0.35, 0.94, 1.0), 0.50)
			mat.emission_enabled = true
			mat.emission = Color(0.28, 0.88, 1.0)
			mat.emission_energy_multiplier = 1.1
		elif is_burning:
			mat.albedo_color = base_col.lerp(Color(1.0, 0.42, 0.12), 0.52)
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.36, 0.08)
			mat.emission_energy_multiplier = 0.95
		elif is_slowed:
			mat.albedo_color = base_col.lerp(Color(0.45, 0.90, 1.0), 0.62)
			mat.emission_enabled = true
			mat.emission = Color(0.24, 0.82, 1.0)
			mat.emission_energy_multiplier = 0.65
		else:
			mat.albedo_color = base_col
			mat.emission_enabled = false

	if _ice_crust_rig != null:
		_ice_crust_rig.visible = is_slowed
		if is_slowed:
			_ice_crust_rig.rotation.y += delta * 0.9
	if _ice_particles != null:
		_ice_particles.emitting = is_slowed
	if _burn_particles != null:
		_burn_particles.emitting = is_burning
	if _shock_rig != null:
		_shock_rig.visible = is_shocked
		if is_shocked:
			for arc: MeshInstance3D in _shock_arcs:
				arc.rotation = Vector3(randf_range(-1.2, 1.2), randf_range(0.0, TAU), randf_range(-1.2, 1.2))
	if _shock_sparks != null:
		_shock_sparks.emitting = is_shocked
