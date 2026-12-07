class_name WaveDirector
extends Node
## Diretor de Ondas autoritativo no Host (Etapa 5 — cronômetro sincronizado de 30s entre rounds + ofertas roguelike).

enum Phase {
	PREPARATION,
	WAVE_ACTIVE,
	INTERMISSION,
	COMPLETED,
	PORTAL_READY,
	EXPLORATION,
}

signal all_waves_completed
signal wave_cleared(wave_index: int)
signal stage_portal_requested(completed_stage_index: int, is_mid_stage: bool)

const LAST_ENEMY_RALLY_INTERVAL: float = 3.2
const PRESSURE_RADIUS: float = 25.0
const PREPARATION_CAP: float = 25.0

const ENEMY_RESOURCES: Dictionary = {
	&"enemy_horde": "res://src/data/resources/enemies/enemy_horde.tres",
	&"enemy_runner": "res://src/data/resources/enemies/enemy_runner.tres",
	&"enemy_brute": "res://src/data/resources/enemies/enemy_brute.tres",
	&"enemy_artillery": "res://src/data/resources/enemies/enemy_artillery.tres",
	&"enemy_support": "res://src/data/resources/enemies/enemy_support.tres",
	&"enemy_boss": "res://src/data/resources/enemies/enemy_boss.tres",
	&"enemy_saboteur": "res://src/data/resources/enemies/enemy_saboteur.tres",
	&"enemy_leaper": "res://src/data/resources/enemies/enemy_leaper.tres",
	&"enemy_shieldbearer": "res://src/data/resources/enemies/enemy_shieldbearer.tres",
}

var current_phase: int = Phase.PREPARATION
var current_wave_index: int = 0
var current_stage_index: int = 1
var stage_portal_enabled: bool = true
var phase_timer: float = 0.0
var active_enemies_count: int = 0
var auto_advance: bool = true
var dynamic_acts_enabled: bool = true
var progression_arsenal_enabled: bool = false
var expedition_defense: bool = false
var current_act: int = 0
var ready_peer_ids: Array[int] = []
var ready_player_count: int = 0
var _preparation_elapsed: float = 0.0
var _preparation_target: float = 0.0
var _rally_timer: float = 0.0
var _last_super_horde_warning: int = 0

var _waves: Array[WaveData] = []
var _spawn_points: Array[Vector3] = []
var _enemies_container: Node3D = null
var _economy_manager: EconomyManager = null
var _roguelike_manager: RoguelikeManager = null
var _spawn_queue: Array[Dictionary] = []
var _pending_drop_pods: Array[Dictionary] = []
var _drop_pod_cursor: int = 0
var _spawn_timer: float = 0.0
var _next_enemy_uid: int = 1
var _wave_idx_cursor: int = 0
var _player_count_at_start: int = 1
var _last_broadcast_sec: int = -1
var _is_large_map: bool = false


func setup(
	map_data: MapData,
	spawn_points: Array[Vector3],
	enemies_container: Node3D,
	economy_manager: EconomyManager,
	roguelike_manager: RoguelikeManager = null
) -> void:
	_waves = map_data.waves if map_data != null else []
	_is_large_map = map_data != null and map_data.id == &"canyon_depot"
	_spawn_points = spawn_points
	_enemies_container = enemies_container
	_economy_manager = economy_manager
	_roguelike_manager = roguelike_manager


func get_total_waves() -> int:
	return maxi(1, _waves.size())


static func get_act_for_wave(wave_index: int) -> int:
	if wave_index <= 3:
		return 1
	return 2 if wave_index <= 7 else 3


static func get_act_title(act_index: int) -> String:
	match act_index:
		1:
			return "RECONHECIMENTO E FORTIFICAÇÃO"
		2:
			return "ESCALADA E CAMPO ABERTO"
		3:
			return "CERCO TOTAL E SUPER-HORDA"
	return ""


static func get_act_subtitle(act_index: int) -> String:
	match act_index:
		1:
			return "Fortifique o CORE e conquiste sucata fora da base."
		2:
			return "Divida o esquadrão entre a defesa e os objetivos de campo."
		3:
			return "Recupere o CORE e prepare a defesa para o confronto final."
	return ""


static func act_roman(act_index: int) -> String:
	return ["", "I", "II", "III"][clampi(act_index, 0, 3)]


static func is_super_horde_wave(wave_index: int) -> bool:
	return wave_index in [9, 10]


static func classify_spawn_entry_mode(enemy_id: StringName, wave_index: int, is_enclosed: bool) -> int:
	if enemy_id == &"enemy_boss":
		return SpawnArrivalVFX.EntryMode.BOSS_IMPACT
	if is_enclosed:
		return SpawnArrivalVFX.EntryMode.BUNKER_GATE
	if enemy_id in [&"enemy_brute", &"enemy_shieldbearer", &"enemy_support"]:
		return SpawnArrivalVFX.EntryMode.DROP_POD
	if wave_index >= 9 and enemy_id in [&"enemy_saboteur", &"enemy_leaper"]:
		return SpawnArrivalVFX.EntryMode.DROP_POD
	return SpawnArrivalVFX.EntryMode.TUNNEL_BREACH


static func preparation_seconds(wave_index: int) -> float:
	match wave_index:
		1:
			return 22.0
		2, 3:
			return 18.0
		8, 9:
			return 21.0
		10:
			return PREPARATION_CAP
	return 23.0


func act_structure_enabled() -> bool:
	return dynamic_acts_enabled and _waves.size() == 10


func begin_exploration() -> void:
	if NetworkManager.is_host():
		_sync_phase_rpc.rpc(Phase.EXPLORATION, 0, 0)
		_sync_phase_timer_rpc.rpc(0.0)


func start_waves(player_count: int) -> void:
	if not NetworkManager.is_host():
		return
	_player_count_at_start = clampi(player_count, 1, 4)
	_wave_idx_cursor = 0
	_pending_drop_pods.clear()
	_drop_pod_cursor = 0
	if _waves.is_empty():
		current_phase = Phase.COMPLETED
		all_waves_completed.emit()
		return
	_begin_preparation_for_current_wave()


func _process(delta: float) -> void:
	if not NetworkManager.is_host():
		if current_phase == Phase.PREPARATION or current_phase == Phase.INTERMISSION:
			phase_timer = maxf(0.0, phase_timer - delta)
		return
	if current_phase in [Phase.COMPLETED, Phase.PORTAL_READY, Phase.EXPLORATION]:
		return

	if not _pending_drop_pods.is_empty():
		_process_pending_drop_pods(delta)

	if current_phase == Phase.PREPARATION or current_phase == Phase.INTERMISSION:
		_preparation_elapsed += delta
		if act_structure_enabled():
			var cards_pending: bool = _roguelike_manager != null and _roguelike_manager.has_any_pending_offer()
			var deadline: float = PREPARATION_CAP if cards_pending else _preparation_target
			phase_timer = maxf(0.0, deadline - _preparation_elapsed)
		else:
			phase_timer = maxf(0.0, phase_timer - delta)
		var sec_now: int = ceili(phase_timer)
		if sec_now != _last_broadcast_sec:
			_last_broadcast_sec = sec_now
			_sync_phase_timer_rpc.rpc(phase_timer)
		if auto_advance and phase_timer <= 0.0:
			_start_active_wave()
		return

	if current_phase == Phase.WAVE_ACTIVE:
		var living: int = _count_alive_enemies()
		if act_structure_enabled() or expedition_defense:
			_tick_wave_pressure(delta, living)
		_process_spawning(delta)
		var alive_now: int = _count_alive_enemies() + _spawn_queue.size() + _pending_drop_pods.size()
		if alive_now != active_enemies_count:
			active_enemies_count = alive_now
			_sync_phase_rpc.rpc(current_phase, current_wave_index, active_enemies_count)

		if alive_now == 0:
			_on_current_wave_cleared()


@rpc("any_peer", "call_local", "reliable")
func request_skip_preparation() -> void:
	if not NetworkManager.is_host():
		return
	if current_phase != Phase.PREPARATION and current_phase != Phase.INTERMISSION:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	_record_ready_vote(sender_id)


func _record_ready_vote(peer_id: int) -> void:
	if not NetworkManager.is_host() or current_phase not in [Phase.PREPARATION, Phase.INTERMISSION]:
		return
	if _roguelike_manager != null and (not _roguelike_manager.get_pending_offer(peer_id).is_empty() or not _roguelike_manager.get_pending_weapon_draft(peer_id).is_empty()):
		return
	if not act_structure_enabled() and not expedition_defense:
		_start_active_wave()
		return
	var participants: Array[int] = _preparation_peers()
	if not participants.has(peer_id) or ready_peer_ids.has(peer_id):
		return
	ready_peer_ids.append(peer_id)
	_sync_readiness.rpc(ready_peer_ids, participants.size())
	if ready_peer_ids.size() == participants.size():
		_start_active_wave()


func discard_readiness(peer_id: int) -> void:
	if not NetworkManager.is_host() or current_phase not in [Phase.PREPARATION, Phase.INTERMISSION]:
		return
	ready_peer_ids.erase(peer_id)
	var participants: Array[int] = _preparation_peers()
	participants.erase(peer_id)
	_sync_readiness.rpc(ready_peer_ids, participants.size())
	if (act_structure_enabled() or expedition_defense) and not participants.is_empty() and ready_peer_ids.size() == participants.size():
		_start_active_wave()


func _preparation_peers() -> Array[int]:
	var peers: Array[int] = []
	var match_world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if match_world != null:
		for player: Node in match_world.players_container.get_children():
			var soldier := player as PlayerSoldier
			if soldier != null and not soldier.is_queued_for_deletion():
				peers.append(soldier.peer_id)
	return peers


@rpc("authority", "call_local", "reliable")
func _sync_readiness(ids: Array[int], participant_count: int) -> void:
	ready_peer_ids = ids.duplicate()
	ready_player_count = participant_count
	EventBus.wave_readiness_changed.emit(ready_peer_ids, ready_player_count)


func force_start_next_wave_for_test() -> void:
	if NetworkManager.is_host() and (current_phase == Phase.PREPARATION or current_phase == Phase.INTERMISSION):
		_start_active_wave()


const STAGE_HP_CURVE: Array[float] = [1.0, 1.55, 2.18, 2.88, 3.65]
const WAVE_MOB_HP: Array[float] = [1.0, 1.04, 1.09, 1.15, 1.22, 1.34, 1.51, 1.67, 1.86, 2.08]
const WAVE_BOSS_HP: Array[float] = [1.0, 1.0, 1.0, 1.0, 1.0, 1.08, 1.16, 0.82, 1.38, 1.58]


func get_wave_hp_multiplier(wave_idx: int, is_boss: bool = false) -> float:
	var w: int = clampi(wave_idx - 1, 0, 9)
	var stage: int = clampi(current_stage_index - 1, 0, STAGE_HP_CURVE.size() - 1)
	var extras: int = clampi(_player_count_at_start - 1, 0, 3)
	return (WAVE_BOSS_HP[w] if is_boss else WAVE_MOB_HP[w]) * STAGE_HP_CURVE[stage] * (1.0 + 0.055 * extras)


func get_wave_damage_multiplier(wave_idx: int) -> float:
	var wave_bonus: float = clampf((float(wave_idx) - 4.0) * 0.045, 0.0, 0.27)
	var stage_bonus: float = 0.12 * float(clampi(current_stage_index - 1, 0, 4))
	return 1.0 + wave_bonus + stage_bonus


func get_scaled_spawn_count(wave: WaveData, entry: Dictionary) -> int:
	var count: int = int(entry.get("count", 1))
	if entry.get("enemy_id") == &"enemy_boss":
		return count
	var extras: int = clampi(_player_count_at_start - 1, 0, 3)
	var player_scale: float = 1.0 + extras * wave.player_count_multiplier_per_extra
	var stage_scale: float = 1.0 + 0.10 * float(clampi(current_stage_index - 1, 0, 4))
	return maxi(1, roundi(count * player_scale * stage_scale))


func resume_after_stage_portal(
	new_waves: Array[WaveData],
	new_spawn_points: Array[Vector3],
	is_mid_stage: bool,
	new_stage_idx: int,
	is_large: bool
) -> void:
	if not NetworkManager.is_host():
		return
	current_stage_index = maxi(1, new_stage_idx)
	_spawn_points = new_spawn_points
	_is_large_map = is_large
	_pending_drop_pods.clear()
	_drop_pod_cursor = 0
	if not new_waves.is_empty():
		_waves = new_waves
		if not is_mid_stage:
			_wave_idx_cursor = 0
	if _wave_idx_cursor >= _waves.size():
		_wave_idx_cursor = 0
	_begin_preparation_for_current_wave()


func schedule_drop_pod_spawn(
	enemy_data: EnemyData, landing_pos: Vector3, delay: float = SpawnArrivalVFX.DROP_POD_DURATION,
	entry_mode: int = SpawnArrivalVFX.EntryMode.DROP_POD
) -> void:
	if not NetworkManager.is_host() or enemy_data == null:
		return
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world != null:
		world.trigger_spawn_arrival_server(landing_pos, entry_mode, enemy_data.id)
	_pending_drop_pods.append({
		"data": enemy_data,
		"pos": landing_pos,
		"timer": maxf(0.05, delay),
	})
	active_enemies_count = _count_alive_enemies() + _spawn_queue.size() + _pending_drop_pods.size()
	_sync_phase_rpc.rpc(current_phase, current_wave_index, active_enemies_count)


func _process_pending_drop_pods(delta: float) -> void:
	for i: int in range(_pending_drop_pods.size() - 1, -1, -1):
		var item: Dictionary = _pending_drop_pods[i]
		var remaining: float = float(item.get("timer", 0.0)) - delta
		if remaining <= 0.0:
			_pending_drop_pods.remove_at(i)
			spawn_single_enemy_server(item["data"] as EnemyData, item["pos"] as Vector3, 1.0, false, true)
		else:
			item["timer"] = remaining


func _is_enclosed_map() -> bool:
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	return world != null and world.map_root != null and world.map_root.is_enclosed_map


func _get_drop_pod_points() -> Array[Vector3]:
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world != null and world.map_root != null:
		return world.map_root.drop_pod_landing_points
	return []


func spawn_single_enemy_server(
	enemy_data: EnemyData,
	world_pos: Vector3,
	hp_factor: float = 1.0,
	optional_field_unit: bool = false,
	skip_arrival_vfx: bool = false
) -> EnemyBase:
	if not NetworkManager.is_host() or _enemies_container == null or enemy_data == null:
		return null
	var packed := load(enemy_data.scene_path) as PackedScene
	if packed == null:
		return null
	var enemy := packed.instantiate() as EnemyBase
	var uid: int = _next_enemy_uid
	_next_enemy_uid += 1
	enemy.name = "Enemy_%d" % uid
	enemy.enemy_data = enemy_data
	enemy.optional_field_unit = optional_field_unit
	var is_boss_unit: bool = (enemy_data.id == &"enemy_boss")
	enemy.apply_wave_scaling(
		get_wave_hp_multiplier(current_wave_index, is_boss_unit) * hp_factor,
		get_wave_damage_multiplier(current_wave_index) * (0.84 if is_boss_unit and current_wave_index == 8 else 1.0)
	)
	enemy.position = world_pos
	_enemies_container.add_child(enemy, true)
	if not skip_arrival_vfx:
		var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
		if world != null:
			var is_enc: bool = _is_enclosed_map()
			var fx_mode: int = classify_spawn_entry_mode(enemy_data.id, current_wave_index, is_enc)
			if fx_mode == SpawnArrivalVFX.EntryMode.DROP_POD:
				fx_mode = SpawnArrivalVFX.EntryMode.BUNKER_GATE if is_enc else SpawnArrivalVFX.EntryMode.TUNNEL_BREACH
			world.trigger_spawn_arrival_server(world_pos, fx_mode, enemy_data.id)
	active_enemies_count = _count_alive_enemies() + _spawn_queue.size() + _pending_drop_pods.size()
	_sync_phase_rpc.rpc(current_phase, current_wave_index, active_enemies_count)
	return enemy


func _begin_preparation_for_current_wave() -> void:
	_prepare_current_wave(Phase.PREPARATION)


func _prepare_current_wave(next_phase: int) -> void:
	var wave: WaveData = _waves[_wave_idx_cursor]
	current_wave_index = wave.wave_index
	current_phase = next_phase
	_preparation_elapsed = 0.0
	_preparation_target = wave.preparation_duration + (5.0 if _is_large_map else 0.0)
	if act_structure_enabled():
		_preparation_target = preparation_seconds(current_wave_index)
		var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
		if world != null:
			world.field_objectives.schedule_for_wave(current_wave_index)
	phase_timer = _preparation_target
	if act_structure_enabled() and _roguelike_manager != null and _roguelike_manager.has_any_pending_offer():
		phase_timer = PREPARATION_CAP
	_last_broadcast_sec = ceili(phase_timer)
	active_enemies_count = 0
	ready_peer_ids.clear()
	_sync_readiness.rpc(ready_peer_ids, _preparation_peers().size())
	_sync_phase_rpc.rpc(current_phase, current_wave_index, 0)
	_sync_phase_timer_rpc.rpc(phase_timer)


func _start_active_wave() -> void:
	var wave: WaveData = _waves[_wave_idx_cursor]
	current_wave_index = wave.wave_index
	current_phase = Phase.WAVE_ACTIVE
	phase_timer = 0.0
	_rally_timer = 0.0
	ready_peer_ids.clear()
	_sync_readiness.rpc(ready_peer_ids, 0)
	_spawn_queue.clear()
	_pending_drop_pods.clear()
	_spawn_timer = 0.0

	_build_spawn_queue(wave)

	active_enemies_count = _spawn_queue.size() + _pending_drop_pods.size() + _count_alive_enemies()
	_sync_phase_rpc.rpc(current_phase, current_wave_index, active_enemies_count)
	_sync_phase_timer_rpc.rpc(0.0)
	if wave.is_boss_wave:
		_trigger_boss_warning_rpc.rpc(&"enemy_boss")
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_wave_supply_drops"):
		match_world.call("spawn_wave_supply_drops")


func _build_spawn_queue(wave: WaveData) -> void:
	var stage_delay: float = 1.0 / (1.0 + 0.10 * float(maxi(0, current_stage_index - 1)))
	var pace: float = (1.14 if _is_large_map else 1.0) * stage_delay
	pace /= 1.0 + 0.075 * float(_player_count_at_start - 1)
	var groups: Array[Dictionary] = []
	var total: int = 0
	for entry: Dictionary in wave.enemy_entries:
		var enemy_id: StringName = entry.get("enemy_id", &"enemy_horde")
		var data: EnemyData = _load_enemy_data(enemy_id)
		if data == null:
			continue
		var count: int = get_scaled_spawn_count(wave, entry)
		total += count
		groups.append({"data": data, "count": count, "placed": 0, "delay": float(entry.get("spawn_delay", 0.8)), "boss": enemy_id == &"enemy_boss"})
	for index: int in total:
		var next: int = 0
		var best: float = INF
		for g: int in groups.size():
			var group: Dictionary = groups[g]
			var placed: int = group["placed"]
			var count: int = group["count"]
			if placed >= count:
				continue
			var fraction: float = (float(placed) + 0.5) / count
			if group["boss"]:
				fraction = 0.02 if placed == 0 else 0.46
			if fraction < best:
				best = fraction
				next = g
		var planned: Dictionary = groups[next]
		var delay: float = clampf(float(planned["delay"]) * pace, 0.29, 1.65)
		_spawn_queue.append({"data": planned["data"], "delay": delay, "spawn_idx": index})
		planned["placed"] = int(planned["placed"]) + 1


func _process_spawning(delta: float) -> void:
	if _spawn_queue.is_empty():
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var item: Dictionary = _spawn_queue.pop_front()
		var data := item["data"] as EnemyData
		var sp_idx: int = posmod(int(item["spawn_idx"]), maxi(1, _spawn_points.size()))
		var pos: Vector3 = _spawn_points[sp_idx] if not _spawn_points.is_empty() else Vector3(0.0, 0.0, -35.0)
		pos += Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))
		var entry_mode: int = classify_spawn_entry_mode(data.id, current_wave_index, _is_enclosed_map()) if data != null else SpawnArrivalVFX.EntryMode.TUNNEL_BREACH
		var pod_points: Array[Vector3] = _get_drop_pod_points() if entry_mode == SpawnArrivalVFX.EntryMode.DROP_POD else ([] as Array[Vector3])
		var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
		if world != null and world.expedition != null:
			schedule_drop_pod_spawn(data, pos, SpawnArrivalVFX.RIFT_OPEN_TIME, SpawnArrivalVFX.EntryMode.TEMPORAL_RIFT)
		elif entry_mode == SpawnArrivalVFX.EntryMode.DROP_POD and not pod_points.is_empty():
			var landing: Vector3 = pod_points[posmod(_drop_pod_cursor, pod_points.size())]
			_drop_pod_cursor += 1
			landing += Vector3(randf_range(-1.1, 1.1), 0.0, randf_range(-1.1, 1.1))
			schedule_drop_pod_spawn(data, landing)
		else:
			spawn_single_enemy_server(data, pos)
		_spawn_timer = float(item["delay"])
		if act_structure_enabled() and is_super_horde_wave(current_wave_index):
			_spawn_timer = maxf(0.27, _spawn_timer * 0.78)


func _on_current_wave_cleared() -> void:
	var wave: WaveData = _waves[_wave_idx_cursor]
	if _economy_manager != null:
		_economy_manager.award_wave_bonus_to_all(wave.completion_scrap_bonus)

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("revive_waiting_players_for_new_round"):
		match_world.call("revive_waiting_players_for_new_round")

	wave_cleared.emit(wave.wave_index)

	if _roguelike_manager != null and (wave.grants_card_reward or (progression_arsenal_enabled and wave.wave_index in [1, 5])):
		var active_peers: Array[int] = []
		if match_world != null:
			var p_cont := match_world.get_node_or_null("PlayersContainer")
			if p_cont != null:
				for p_node: Node in p_cont.get_children():
					var p := p_node as PlayerSoldier
					if p != null:
						active_peers.append(p.peer_id)
		if active_peers.is_empty():
			active_peers.append(1)
		if progression_arsenal_enabled and wave.wave_index in [1, 5]:
			_roguelike_manager.offer_elemental_weapon_draft(active_peers, wave.wave_index)
		elif wave.grants_card_reward:
			_roguelike_manager.offer_cards_for_wave(active_peers, wave.wave_index)

	_wave_idx_cursor += 1
	if stage_portal_enabled and wave.wave_index == 5 and _wave_idx_cursor < _waves.size():
		current_phase = Phase.PORTAL_READY
		phase_timer = 0.0
		_sync_phase_rpc.rpc(current_phase, current_wave_index, 0)
		_sync_phase_timer_rpc.rpc(0.0)
		stage_portal_requested.emit(current_stage_index, true)
		return

	if _wave_idx_cursor >= _waves.size():
		if stage_portal_enabled and _waves.size() >= 5 and current_stage_index < 5:
			current_phase = Phase.PORTAL_READY
			phase_timer = 0.0
			_sync_phase_rpc.rpc(current_phase, current_wave_index, 0)
			_sync_phase_timer_rpc.rpc(0.0)
			stage_portal_requested.emit(current_stage_index, false)
			return
		current_phase = Phase.COMPLETED
		phase_timer = 0.0
		_sync_phase_rpc.rpc(current_phase, current_wave_index, 0)
		_sync_phase_timer_rpc.rpc(0.0)
		all_waves_completed.emit()
	else:
		_prepare_current_wave(Phase.INTERMISSION)


func _tick_wave_pressure(delta: float, living: int) -> void:
	_rally_timer -= delta
	if living <= 3 and not _spawn_queue.is_empty():
		_spawn_timer = minf(_spawn_timer, 0.43)
	if _rally_timer > 0.0 or _enemies_container == null:
		return
	_rally_timer = LAST_ENEMY_RALLY_INTERVAL
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world == null or world.core_machine == null:
		return
	var units: Array[EnemyBase] = []
	var near_core: int = 0
	for child: Node in _enemies_container.get_children():
		var enemy := child as EnemyBase
		if enemy == null or enemy.optional_field_unit or enemy.health <= 0.0:
			continue
		units.append(enemy)
		if enemy.global_position.distance_squared_to(world.core_machine.global_position) <= PRESSURE_RADIUS * PRESSURE_RADIUS:
			near_core += 1
	if near_core == 0 and not _spawn_queue.is_empty():
		_spawn_timer = minf(_spawn_timer, 0.34)
	if _spawn_queue.is_empty() and _pending_drop_pods.is_empty() and (living <= 3 or near_core == 0):
		for enemy: EnemyBase in units:
			if enemy.global_position.distance_squared_to(world.core_machine.global_position) > PRESSURE_RADIUS * PRESSURE_RADIUS:
				enemy.rally_toward_core(world.core_machine)


func _count_alive_enemies() -> int:
	if _enemies_container == null:
		return 0
	var total: int = 0
	for child: Node in _enemies_container.get_children():
		var enemy := child as EnemyBase
		if enemy != null and not enemy.optional_field_unit and not enemy.is_queued_for_deletion():
			total += 1
	return total


func _load_enemy_data(enemy_id: StringName) -> EnemyData:
	if ENEMY_RESOURCES.has(enemy_id):
		return load(str(ENEMY_RESOURCES[enemy_id])) as EnemyData
	return null


@rpc("authority", "call_local", "reliable")
func _sync_phase_rpc(phase_id: int, wave_idx: int, active_enemies: int) -> void:
	current_phase = phase_id
	current_wave_index = wave_idx
	active_enemies_count = active_enemies
	var act: int = get_act_for_wave(wave_idx) if act_structure_enabled() else 0
	if act != current_act:
		current_act = act
		_last_super_horde_warning = 0
		if act > 0:
			EventBus.act_changed.emit(act, get_act_title(act), get_act_subtitle(act))
	var final_assault: bool = (act == 3 and is_super_horde_wave(wave_idx)) or (expedition_defense and wave_idx == get_total_waves())
	if phase_id == Phase.WAVE_ACTIVE and final_assault and _last_super_horde_warning != wave_idx:
		_last_super_horde_warning = wave_idx
		EventBus.super_horde_started.emit(wave_idx)
	EventBus.phase_changed.emit(phase_id, wave_idx, active_enemies)


@rpc("authority", "call_local", "unreliable")
func _sync_phase_timer_rpc(seconds_left: float) -> void:
	phase_timer = seconds_left
	EventBus.phase_timer_updated.emit(seconds_left)


@rpc("authority", "call_local", "reliable")
func _trigger_boss_warning_rpc(boss_id: StringName) -> void:
	EventBus.boss_warning_triggered.emit(boss_id)
