class_name AutoTurret
extends DefenseStructure
## Torreta Metralhadora Automática: disparo contínuo versátil contra Horda e Corredores.


func _on_structure_ready() -> void:
	if structure_data == null:
		structure_data = load("res://src/data/resources/structures/auto_turret.tres") as StructureData
		if structure_data != null:
			max_health = structure_data.max_health
			health = max_health
	target_priority = TargetPriority.CLOSEST_TO_CORE


func _tick_structure_behavior(delta: float) -> void:
	if operator_peer_id > 0:
		_tick_manual_control(delta)
		return
	var target: Node3D = _acquire_target()
	if target == null:
		_idle_scan_time += delta
		turret_yaw = lerp_angle(turret_yaw, sin(_idle_scan_time * 0.75) * 1.1, minf(1.0, delta * 1.8))
		return

	var aim_vec: Vector3 = target.global_position - global_position
	aim_vec.y = 0.0
	if aim_vec.length_squared() > 0.001:
		var desired_yaw: float = atan2(aim_vec.x, aim_vec.z)
		turret_yaw = lerp_angle(turret_yaw, desired_yaw, minf(1.0, delta * 12.0))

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
		turret_yaw = lerp_angle(turret_yaw, desired_yaw, minf(1.0, delta * 20.0))
	if op.input_state != null and op.input_state.is_firing and _fire_cooldown <= 0.0:
		_fire_manual_at(aim_pos)


func _fire_manual_at(aim_pos: Vector3) -> void:
	var rate: float = get_effective_fire_rate()
	var dmg: float = get_effective_damage()
	var rng: float = get_effective_range() + 3.5
	_fire_cooldown = 1.0 / maxf(0.1, rate)

	var origin: Vector3 = global_position + Vector3(0.0, 1.3, 0.0)
	var target_pt: Vector3 = aim_pos + Vector3(0.0, 0.85, 0.0)
	if absf(aim_pos.y - global_position.y) < 0.4:
		target_pt.y = origin.y
	var dir: Vector3 = (target_pt - origin).normalized()
	if dir.length_squared() < 0.001:
		dir = Vector3(sin(turret_yaw), 0.0, cos(turret_yaw)).normalized()
	origin += dir * 0.9

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_projectile_server"):
		match_world.call(
			"spawn_projectile_server",
			origin,
			dir,
			72.0,
			dmg,
			rng + 2.0,
			true,
			operator_peer_id,
			&"weapon",
			0.0,
			0,
			&"bullet",
			false,
			has_shock_tag()
		)
	_trigger_turret_fire_fx_rpc.rpc(0.14, Color(1.0, 0.85, 0.25), false)


func _fire_at(target: Node3D) -> void:
	var rate: float = get_effective_fire_rate()
	var dmg: float = get_effective_damage()
	var rng: float = get_effective_range()
	_fire_cooldown = 1.0 / maxf(0.1, rate)

	var origin: Vector3 = global_position + Vector3(0.0, 1.3, 0.0)
	var dir: Vector3 = (target.global_position + Vector3(0.0, 0.7, 0.0) - origin).normalized()
	origin += dir * 0.9

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_projectile_server"):
		match_world.call(
			"spawn_projectile_server",
			origin,
			dir,
			64.0,
			dmg,
			rng + 2.0,
			true,
			owner_peer_id,
			&"turret",
			0.0,
			0,
			&"bullet",
			false,
			has_shock_tag()
		)
	_trigger_turret_fire_fx_rpc.rpc(0.14, Color(1.0, 0.85, 0.25), false)
