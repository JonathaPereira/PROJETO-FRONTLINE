class_name CannonTurret
extends DefenseStructure
## Torreta de Canhão: disparos lentos de alto dano explosivo (ideal contra Brutamontes).

const CANNON_AOE_RADIUS: float = 2.5


func _on_structure_ready() -> void:
	if structure_data == null:
		structure_data = load("res://src/data/resources/structures/cannon_turret.tres") as StructureData
		if structure_data != null:
			max_health = structure_data.max_health
			health = max_health
	target_priority = TargetPriority.STRONGEST


func _tick_structure_behavior(delta: float) -> void:
	if operator_peer_id > 0:
		_tick_manual_control(delta)
		return
	var target: Node3D = _acquire_target()
	if target == null:
		return

	var aim_vec: Vector3 = target.global_position - global_position
	aim_vec.y = 0.0
	if aim_vec.length_squared() > 0.001:
		var desired_yaw: float = atan2(aim_vec.x, aim_vec.z)
		turret_yaw = lerp_angle(turret_yaw, desired_yaw, minf(1.0, delta * 7.5))

	if _fire_cooldown <= 0.0:
		_fire_at(target)


func _tick_manual_control(delta: float) -> void:
	var op: PlayerSoldier = _get_operator_player()
	if op == null or op.life_state != PlayerSoldier.LifeState.ALIVE or op.mounted_turret_uid != structure_uid:
		operator_peer_id = 0
		return
	var aim_pos: Vector3 = op.get_aim_world_position()
	var aim_vec: Vector3 = aim_pos - global_position
	aim_vec.y = 0.0
	if aim_vec.length_squared() > 0.001:
		var desired_yaw: float = atan2(aim_vec.x, aim_vec.z)
		turret_yaw = lerp_angle(turret_yaw, desired_yaw, minf(1.0, delta * 16.0))
	if op.input_state != null and op.input_state.is_firing and _fire_cooldown <= 0.0:
		_fire_manual_at(aim_pos)


func _fire_manual_at(aim_pos: Vector3) -> void:
	var rate: float = get_effective_fire_rate()
	var dmg: float = get_effective_damage()
	var rng: float = get_effective_range() + 4.0
	_fire_cooldown = 1.0 / maxf(0.1, rate)

	var origin: Vector3 = global_position + Vector3(0.0, 1.45, 0.0)
	var target_pt: Vector3 = aim_pos + Vector3(0.0, 0.85, 0.0)
	if absf(aim_pos.y - global_position.y) < 0.4:
		target_pt.y = origin.y
	var dir: Vector3 = (target_pt - origin).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector3(sin(turret_yaw), 0.0, cos(turret_yaw)).normalized()
	origin += dir * 1.1

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_projectile_server"):
		match_world.call(
			"spawn_projectile_server",
			origin,
			dir,
			52.0,
			dmg,
			rng + 3.0,
			true,
			operator_peer_id,
			&"weapon",
			CANNON_AOE_RADIUS * 1.15,
			0,
			&"cannon",
			false,
			has_shock_tag()
		)
	_trigger_turret_fire_fx_rpc.rpc(0.36, Color(1.0, 0.45, 0.12), true)


func _fire_at(target: Node3D) -> void:
	var rate: float = get_effective_fire_rate()
	var dmg: float = get_effective_damage()
	var rng: float = get_effective_range()
	_fire_cooldown = 1.0 / maxf(0.1, rate)

	var origin: Vector3 = global_position + Vector3(0.0, 1.45, 0.0)
	var dir: Vector3 = (target.global_position + Vector3(0.0, 0.75, 0.0) - origin).normalized()
	origin += dir * 1.1

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_projectile_server"):
		match_world.call(
			"spawn_projectile_server",
			origin,
			dir,
			46.0,
			dmg,
			rng + 3.0,
			true,
			owner_peer_id,
			&"turret",
			CANNON_AOE_RADIUS,
			0,
			&"cannon",
			false,
			has_shock_tag()
		)
	_trigger_turret_fire_fx_rpc.rpc(0.36, Color(1.0, 0.45, 0.12), true)
