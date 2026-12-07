class_name FieldObjectiveManager
extends Node
## Controla objetivos opcionais e suas recompensas no host.

const EXTRACTOR: StringName = &"extractor"
const CORE_OVERCHARGE: StringName = &"core_overcharge"
const ELITE_BOUNTY: StringName = &"elite_bounty"
const FIELD_DURATION: float = 55.0
const CAPTURE_RADIUS: float = 4.5
const MIN_CORE_DISTANCE: float = 18.0
const PAD_CLEARANCE: float = 6.25
const UPDATE_INTERVAL: float = 0.20
const ELITE_HP_FACTOR: float = 1.35
const WAVE_OBJECTIVES := {3: EXTRACTOR, 4: CORE_OVERCHARGE, 6: ELITE_BOUNTY, 7: CORE_OVERCHARGE, 10: CORE_OVERCHARGE}
const LOCATIONS := [
	Vector2(6.2, 0.0), Vector2(-6.2, 0.0), Vector2(0.0, 6.2), Vector2(0.0, -6.2),
	Vector2(4.5, 4.5), Vector2(-4.5, -4.5), Vector2(-4.5, 4.5), Vector2(4.5, -4.5),
	Vector2.ZERO,
]

var active_id: int = 0
var kind: StringName = &""
var progress: float = 0.0
var time_left: float = 0.0
var objective_position: Vector3 = Vector3.ZERO
var _next_id: int = 1
var _visual: FieldObjectiveNode
var _world: MatchWorld
var _elite: EnemyBase
var _guards: Array[EnemyBase] = []
var _remaining_to_broadcast: float = 0.0
var _scheduled_waves: Dictionary = {}
var _queued_objectives: Array[StringName] = []
var _placement_retry: float = 0.0


func setup(world: MatchWorld) -> void:
	_world = world


static func title_for(objective: StringName) -> String:
	match objective:
		EXTRACTOR:
			return "Extrator de Sucata"
		CORE_OVERCHARGE:
			return "Relé de Sobrecarga do CORE"
		ELITE_BOUNTY:
			return "Alvo Batedor Elite"
	return ""


static func reward_for(objective: StringName) -> String:
	match objective:
		EXTRACTOR:
			return "+90 sucatas por jogador vivo"
		CORE_OVERCHARGE:
			return "+40% escudo • +15% casco • recarga reforçada"
		ELITE_BOUNTY:
			return "+70 sucatas • carta bônus"
	return ""


static func capture_step(objective: StringName, occupants: int, delta: float) -> float:
	if occupants <= 0 or objective == ELITE_BOUNTY:
		return 0.0
	var duration: float = 8.0 if objective == CORE_OVERCHARGE else 10.0
	var speed: float = minf(1.6, 1.0 + 0.20 * float(occupants - 1))
	return delta * speed / duration


func schedule_for_wave(wave: int) -> void:
	if not NetworkManager.is_host() or not WAVE_OBJECTIVES.has(wave) or _scheduled_waves.has(wave):
		return
	_scheduled_waves[wave] = true
	_queued_objectives.append(WAVE_OBJECTIVES[wave])
	_placement_retry = 0.0


func spawn_objective_server(objective: StringName, duration: float = FIELD_DURATION) -> bool:
	if not NetworkManager.is_host() or _world == null or active_id != 0 or title_for(objective).is_empty():
		return false
	if _world.mission_manager.is_match_over or _world._is_transitioning_stage:
		return false
	var position: Vector3 = _choose_position(_next_id)
	if not position.is_finite():
		return false
	if objective == ELITE_BOUNTY:
		var target: StringName = &"enemy_brute" if _next_id % 2 == 1 else &"enemy_artillery"
		_elite = _spawn_field_enemy(target, position, ELITE_HP_FACTOR)
		if _elite == null:
			return false
	var assigned_id: int = _next_id
	_next_id += 1
	_sync_begin.rpc(assigned_id, objective, position, maxf(0.1, duration))
	_remaining_to_broadcast = UPDATE_INTERVAL
	if objective == EXTRACTOR:
		_spawn_guards(position)
	return true


func _spawn_guards(position: Vector3) -> void:
	var num_guards: int = 3 if _world.players_container.get_child_count() >= 3 else 2
	var offsets: Array[Vector3] = [Vector3(3.5, 0, 0), Vector3(-3.5, 0, 0), Vector3(0, 0, 3.5), Vector3(0, 0, -3.5), Vector3(2.7, 0, 2.7), Vector3(-2.7, 0, -2.7)]
	for offset: Vector3 in offsets:
		var spawn_pos: Vector3 = _validated_ground(position + offset, 2.1)
		if not spawn_pos.is_finite():
			continue
		var eid: StringName = &"enemy_runner" if _guards.size() % 2 else &"enemy_horde"
		var enemy: EnemyBase = _spawn_field_enemy(eid, spawn_pos, 1.0)
		if enemy != null:
			_guards.append(enemy)
		if _guards.size() == num_guards:
			return


func _spawn_field_enemy(enemy_id: StringName, position: Vector3, hp_factor: float) -> EnemyBase:
	var data: EnemyData = _world.wave_director._load_enemy_data(enemy_id)
	return _world.wave_director.spawn_single_enemy_server(data, position, hp_factor, true)


func _choose_position(seed_value: int) -> Vector3:
	var arena: OutpostAlphaMap = _world.map_root
	var sources: Array[Vector3] = arena.supply_drop_positions
	for i: int in sources.size():
		var base: Vector3 = sources[posmod(seed_value + i - 1, sources.size())]
		for offset: Vector2 in LOCATIONS:
			var candidate: Vector3 = _validated_ground(base + Vector3(offset.x, 0, offset.y), PAD_CLEARANCE)
			if candidate.is_finite():
				return candidate
	for radius: float in [23.0, 31.0, 38.0]:
		for i: int in range(12):
			var angle: float = TAU * float(posmod(seed_value + i, 12)) / 12.0
			var candidate: Vector3 = _validated_ground(_world.core_machine.global_position + Vector3(sin(angle), 0, cos(angle)) * radius, PAD_CLEARANCE)
			if candidate.is_finite():
				return candidate
	return Vector3.INF


func _validated_ground(candidate: Vector3, pad_radius: float) -> Vector3:
	var arena: OutpostAlphaMap = _world.map_root
	var flat := Vector2(candidate.x, candidate.z)
	var core: Vector3 = _world.core_machine.global_position
	if flat.distance_to(Vector2(core.x, core.z)) < MIN_CORE_DISTANCE:
		return Vector3.INF
	if maxf(absf(flat.x), absf(flat.y)) > arena.map_half_extent - 4.5:
		return Vector3.INF
	for pad: Vector3 in arena.turret_pad_positions:
		if flat.distance_to(Vector2(pad.x, pad.z)) < pad_radius:
			return Vector3.INF
	var path: PackedVector3Array = _world.nav_validator.get_grid_path(core, candidate)
	if path.is_empty() or Vector2(path[-1].x, path[-1].z).distance_to(flat) > 1.47:
		return Vector3.INF
	var cast: Dictionary = SurfaceAudio.raycast_ground(
		_world.get_world_3d().direct_space_state, candidate + Vector3.UP * 1.3, candidate + Vector3.DOWN * 1.6
	)
	if cast.is_empty() or (cast["normal"] as Vector3).y < 0.88:
		return Vector3.INF
	var ground: Vector3 = cast["position"]
	for hazard: HazardZone in arena.hazard_zones:
		if hazard.contains_world_point(ground):
			return Vector3.INF
	return ground


func _physics_process(delta: float) -> void:
	if active_id == 0:
		if NetworkManager.is_host() and not _queued_objectives.is_empty():
			_placement_retry -= delta
			if _placement_retry <= 0.0:
				_placement_retry = 0.55
				if spawn_objective_server(_queued_objectives[0]):
					_queued_objectives.pop_front()
		return
	time_left = maxf(0.0, time_left - delta)
	if not NetworkManager.is_host():
		return
	if time_left <= 0.0:
		_resolve(false)
		return
	if kind == ELITE_BOUNTY:
		if not is_instance_valid(_elite):
			_resolve(false)
			return
		objective_position = _elite.global_position
		progress = 1.0 - clampf(_elite.health / maxf(1.0, _elite.max_health), 0.0, 1.0)
	else:
		progress = minf(1.0, progress + capture_step(kind, _count_occupants(), delta))
		if progress >= 1.0:
			_resolve(true)
			return
	_remaining_to_broadcast -= delta
	if _remaining_to_broadcast <= 0.0:
		_remaining_to_broadcast = UPDATE_INTERVAL
		_sync_progress.rpc(active_id, progress, time_left, objective_position)


func _count_occupants() -> int:
	var count: int = 0
	for player: Node in _world.players_container.get_children():
		var soldier := player as PlayerSoldier
		if soldier == null or soldier.life_state != PlayerSoldier.LifeState.ALIVE:
			continue
		var offset: Vector3 = soldier.global_position - objective_position
		if absf(offset.y) <= 1.85 and Vector2(offset.x, offset.z).length_squared() <= CAPTURE_RADIUS * CAPTURE_RADIUS:
			count += 1
	return count


func notify_enemy_killed(enemy: EnemyBase) -> void:
	if NetworkManager.is_host() and active_id != 0 and kind == ELITE_BOUNTY and enemy == _elite:
		_elite = null
		_resolve(true)


func cancel_for_transition() -> void:
	if not NetworkManager.is_host():
		return
	_queued_objectives.clear()
	_scheduled_waves.clear()
	if active_id != 0:
		_resolve(false, false)


func _resolve(success: bool, announce: bool = true) -> void:
	var finished_kind: StringName = kind
	var position: Vector3 = objective_position
	var reward: String = reward_for(finished_kind)
	_sync_end.rpc(active_id, success, announce)
	for guard: EnemyBase in _guards:
		if is_instance_valid(guard) and not guard.is_queued_for_deletion():
			guard.queue_free()
	_guards.clear()
	if is_instance_valid(_elite) and not _elite.is_queued_for_deletion():
		_elite.queue_free()
	_elite = null
	if not success:
		return
	if finished_kind == CORE_OVERCHARGE:
		_world.core_machine.apply_field_overcharge()
	else:
		var eligible: Array[int] = []
		for player: Node in _world.players_container.get_children():
			var soldier := player as PlayerSoldier
			if soldier != null and (finished_kind == ELITE_BOUNTY or soldier.life_state == PlayerSoldier.LifeState.ALIVE):
				eligible.append(soldier.peer_id)
				_world.economy_manager.award_scrap(soldier.peer_id, 70 if finished_kind == ELITE_BOUNTY else 90, &"field_objective")
		if finished_kind == ELITE_BOUNTY:
			_world.roguelike_manager.offer_field_bonus(eligible, _world.wave_director.current_wave_index)
	_world.spawn_floating_text_server(position + Vector3.UP * 1.6, reward, FieldObjectiveNode.tint_for(finished_kind))


@rpc("authority", "call_local", "reliable")
func _sync_begin(id: int, objective: StringName, position: Vector3, duration: float) -> void:
	_clear_visual()
	active_id = id
	kind = objective
	objective_position = position
	time_left = duration
	progress = 0.0
	_visual = FieldObjectiveNode.new()
	_visual.name = "FieldObjective_%d" % id
	_world.effects_container.add_child(_visual)
	_visual.global_position = position
	_visual.setup(kind, _visual_radius())
	_publish_state()


@rpc("authority", "call_local", "unreliable_ordered", 1)
func _sync_progress(id: int, fraction: float, remaining: float, position: Vector3) -> void:
	if active_id != id:
		return
	progress = fraction
	time_left = remaining
	objective_position = position
	if is_instance_valid(_visual):
		_visual.global_position = position
		_visual.show_progress(progress, _visual_radius())
	_publish_state()


@rpc("authority", "call_local", "reliable")
func _sync_end(id: int, success: bool, announce: bool) -> void:
	if active_id != id:
		return
	var title: String = title_for(kind)
	var reward: String = reward_for(kind)
	active_id = 0
	kind = &""
	progress = 0.0
	time_left = 0.0
	_clear_visual()
	_publish_state()
	if announce:
		EventBus.field_objective_resolved.emit(success, title, reward if success else "")


func _clear_visual() -> void:
	if is_instance_valid(_visual):
		_visual.hide()
		_visual.queue_free()
	_visual = null


func _visual_radius() -> float:
	return 1.38 if kind == ELITE_BOUNTY else CAPTURE_RADIUS


func _publish_state() -> void:
	EventBus.field_objective_updated.emit(active_id != 0, kind, title_for(kind), progress, time_left, objective_position)
