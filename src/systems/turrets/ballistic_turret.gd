class_name BallisticTurret
extends DefenseStructure
## Controle de tiro das duas torretas balísticas.

const CANNON_AOE_RADIUS: float = 2.5


func _tick_structure_behavior(delta: float) -> void:
	if operator_peer_id > 0:
		_tick_manual_control(delta)
		return
	var target: Node3D = _acquire_target()
	if target == null:
		_idle_scan_time += delta
		var scan: Vector3 = Vector3.BACK.rotated(Vector3.UP, sin(_idle_scan_time * 0.65) * 1.1)
		track_point(global_position + _turret_head_base_pos + scan * 10.0, delta, false)
		target_locked = false
		return
	var aim_point: Vector3 = target.get_shot_body_center() if target is EnemyBase else target.global_position + Vector3.UP * 0.72
	var aligned: bool = track_point(aim_point, delta, false)
	if aligned and _fire_cooldown <= 0.0:
		_fire_ballistic(false)


func _tick_manual_control(delta: float) -> void:
	var op: PlayerSoldier = _get_operator_player()
	if op == null or op.life_state != PlayerSoldier.LifeState.ALIVE or op.mounted_turret_uid != structure_uid:
		operator_peer_id = 0
		return
	var aim_pos: Vector3 = op.get_aim_world_position()
	var point: Vector3 = aim_pos if op.input_state.is_fps_aim else aim_pos + Vector3.UP * 0.85
	var aligned: bool = track_point(point, delta, true)
	if aligned and op.input_state.is_firing and _fire_cooldown <= 0.0:
		_fire_ballistic(true)


func _fire_ballistic(manual: bool) -> void:
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world == null:
		return
	var cannon: bool = structure_data.id == &"cannon_turret"
	var speed: float = 46.0 if cannon else 64.0
	var reach: float = get_effective_range() + (3.0 if cannon else 2.0)
	var radius: float = CANNON_AOE_RADIUS if cannon else 0.0
	var credit: int = owner_peer_id
	var source: StringName = &"turret_ballistic"
	if manual:
		speed = 52.0 if cannon else 72.0
		reach += 4.0 if cannon else 3.5
		radius *= 1.15
		credit = operator_peer_id
		source = &"gunner_ballistic"
	_fire_cooldown = 1.0 / maxf(0.1, get_effective_fire_rate())
	world.spawn_projectile_server(muzzle_position(), bore_direction(), speed, get_effective_damage(),
		reach, true, credit, source, radius, 0, &"cannon" if cannon else &"bullet", false, has_shock_tag())
	if cannon:
		_trigger_turret_fire_fx_rpc.rpc(0.36, Color(1.0, 0.45, 0.12), true)
	else:
		_trigger_turret_fire_fx_rpc.rpc(0.14, Color(1.0, 0.85, 0.25), false)
