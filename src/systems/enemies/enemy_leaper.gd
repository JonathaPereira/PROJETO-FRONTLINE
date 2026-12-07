class_name EnemyLeaper
extends EnemyBase

enum LeapState { READY, WINDUP, AIRBORNE, RECOVERY }

const WINDUP_TIME: float = 0.55
const RECOVERY_TIME: float = 0.45
const LEAP_COOLDOWN: float = 4.2
const LEAP_GRAVITY: float = 24.0
const MIN_LEAP_DISTANCE: float = 6.5
const MAX_LEAP_DISTANCE: float = 14.5
const LANDING_RADIUS: float = 2.55

var leap_state: int = LeapState.READY
var _leap_time_left: float = 0.0
var _leap_cooldown_left: float = 0.0
var _leap_target: PlayerSoldier
var _leap_goal: Vector3
var _chassis_optic: StandardMaterial3D


func _enter_tree() -> void:
	super._enter_tree()
	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null and sync.replication_config != null:
		sync.replication_config.add_property(^".:leap_state")
		sync.replication_config.property_set_replication_mode(^".:leap_state", SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)


func _score_candidate(candidate: Node3D, base_priority: float, recent_threat: bool) -> float:
	var score: float = super._score_candidate(candidate, base_priority, recent_threat)
	var player := candidate as PlayerSoldier
	if player == null:
		return score
	if global_position.distance_squared_to(player.global_position) > 24.0 * 24.0:
		return score + 0.35
	var separation: float = 12.0
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var teammate := node as PlayerSoldier
		if teammate == null or teammate == player or teammate.life_state != PlayerSoldier.LifeState.ALIVE:
			continue
		separation = minf(separation, teammate.global_position.distance_to(player.global_position))
	var isolation_bonus: float = 1.25 * smoothstep(3.0, 12.0, separation)
	var speed: float = Vector2(player.velocity.x, player.velocity.z).length()
	var movement_bonus: float = 0.60 * smoothstep(1.5, PlayerSoldier.MOVE_SPEED, speed)
	return score + 0.70 + isolation_bonus + movement_bonus


func critical_damage_factor() -> float:
	return 2.05 if leap_state == LeapState.RECOVERY else super.critical_damage_factor()


func _tick_special_motion(delta: float) -> bool:
	_leap_cooldown_left = maxf(0.0, _leap_cooldown_left - delta)
	if leap_state == LeapState.READY:
		var player := _current_target as PlayerSoldier
		if _leap_cooldown_left > 0.0 or not is_on_floor() or not _can_leap_at(player):
			return false
		_start_leap(player)
		return true
	_leap_time_left -= delta
	match leap_state:
		LeapState.WINDUP:
			velocity = Vector3(0.0, -0.5, 0.0)
			move_and_slide()
			if _leap_time_left <= 0.0:
				_launch_leap()
		LeapState.AIRBORNE:
			velocity.y -= LEAP_GRAVITY * delta
			move_and_slide()
			if is_on_floor() and velocity.y <= 0.0:
				_finish_leap()
		LeapState.RECOVERY:
			velocity = Vector3(0.0, -0.5, 0.0)
			move_and_slide()
			if _leap_time_left <= 0.0:
				leap_state = LeapState.READY
	return true


func _can_leap_at(player: PlayerSoldier) -> bool:
	if not is_instance_valid(player) or not _is_target_valid(player):
		return false
	var offset: Vector3 = player.global_position - global_position
	var distance: float = Vector2(offset.x, offset.z).length()
	if distance < MIN_LEAP_DISTANCE or distance > MAX_LEAP_DISTANCE or absf(offset.y) > 1.55:
		return false
	var from: Vector3 = global_position + Vector3.UP * 1.86
	var to: Vector3 = player.global_position + Vector3.UP * 1.62
	var ray := PhysicsRayQueryParameters3D.create(from, to, MASK_LOS | 16)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _start_leap(player: PlayerSoldier) -> void:
	if not NetworkManager.is_host():
		return
	_leap_target = player
	leap_state = LeapState.WINDUP
	_leap_time_left = WINDUP_TIME
	_leap_cooldown_left = LEAP_COOLDOWN
	var lead: Vector3 = Vector3(player.velocity.x, 0.0, player.velocity.z).limit_length(5.0) * 0.38
	var offset: Vector3 = player.global_position + lead - global_position
	offset.y = 0.0
	var direction: Vector3 = offset.normalized()
	facing_yaw = atan2(direction.x, direction.z)
	_leap_goal = global_position + direction * clampf(offset.length() - 1.9, 3.0, 13.3)
	var ground := PhysicsRayQueryParameters3D.create(_leap_goal + Vector3.UP * 1.6, _leap_goal + Vector3.DOWN * 3.0, MASK_LOS)
	var projected: Dictionary = get_world_3d().direct_space_state.intersect_ray(ground)
	var marker: Vector3 = projected.get("position", _leap_goal)
	_warn_attack(marker, LANDING_RADIUS, WINDUP_TIME, Color(1.0, 0.28, 0.13))


func _launch_leap() -> void:
	var offset: Vector3 = _leap_goal - global_position
	var flight: float = clampf(0.77 + offset.length() * 0.018, 0.83, 1.04)
	velocity = Vector3(offset.x / flight, flight * LEAP_GRAVITY * 0.5, offset.z / flight)
	leap_state = LeapState.AIRBORNE
	_trigger_attack_anim_rpc.rpc()


func _finish_leap() -> void:
	leap_state = LeapState.RECOVERY
	_leap_time_left = RECOVERY_TIME
	if is_instance_valid(_leap_target) and _is_target_valid(_leap_target):
		var offset: Vector3 = _leap_target.global_position - global_position
		if Vector2(offset.x, offset.z).length() <= LANDING_RADIUS and absf(offset.y) <= 1.4:
			_leap_target.apply_damage(enemy_data.attack_damage * wave_damage_scale, 0, &"enemy", global_position)
	_leap_target = null


func _update_visuals(delta: float) -> void:
	super._update_visuals(delta)
	if visual_root == null or not _uses_movement_audio:
		return
	var winding_up: bool = leap_state == LeapState.WINDUP
	var target_height: float = 0.88 if winding_up else (0.95 if leap_state == LeapState.RECOVERY else 1.0)
	visual_root.scale.y = move_toward(visual_root.scale.y, target_height, delta * 1.25)
	if _chassis_optic == null:
		var slit := visual_root.get_node_or_null("TacticalRig/OpticalSlit") as MeshInstance3D
		if slit != null:
			_chassis_optic = slit.material_override as StandardMaterial3D
	if _chassis_optic != null:
		_chassis_optic.emission_energy_multiplier = 2.35 if winding_up else 1.26
