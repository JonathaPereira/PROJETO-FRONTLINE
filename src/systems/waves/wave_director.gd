class_name WaveDirector
extends Node
## Diretor de Ondas autoritativo no Host (Etapa 5 — cronômetro sincronizado de 30s entre rounds + ofertas roguelike).

enum Phase {
	PREPARATION,
	WAVE_ACTIVE,
	INTERMISSION,
	COMPLETED,
	PORTAL_READY,
}

signal all_waves_completed
signal wave_cleared(wave_index: int)
signal stage_portal_requested(completed_stage_index: int, is_mid_stage: bool)

const ENEMY_RESOURCES: Dictionary = {
	&"enemy_horde": "res://src/data/resources/enemies/enemy_horde.tres",
	&"enemy_runner": "res://src/data/resources/enemies/enemy_runner.tres",
	&"enemy_brute": "res://src/data/resources/enemies/enemy_brute.tres",
	&"enemy_artillery": "res://src/data/resources/enemies/enemy_artillery.tres",
	&"enemy_support": "res://src/data/resources/enemies/enemy_support.tres",
	&"enemy_boss": "res://src/data/resources/enemies/enemy_boss.tres",
}

var current_phase: int = Phase.PREPARATION
var current_wave_index: int = 0
var current_stage_index: int = 1
var stage_portal_enabled: bool = true
var phase_timer: float = 0.0
var active_enemies_count: int = 0
var auto_advance: bool = true

var _waves: Array[WaveData] = []
var _spawn_points: Array[Vector3] = []
var _enemies_container: Node3D = null
var _economy_manager: EconomyManager = null
var _roguelike_manager: RoguelikeManager = null
var _spawn_queue: Array[Dictionary] = []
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


func start_waves(player_count: int) -> void:
	if not NetworkManager.is_host():
		return
	_player_count_at_start = maxi(1, player_count)
	_wave_idx_cursor = 0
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
	if current_phase == Phase.COMPLETED or current_phase == Phase.PORTAL_READY:
		return

	if current_phase == Phase.PREPARATION or current_phase == Phase.INTERMISSION:
		phase_timer = maxf(0.0, phase_timer - delta)
		var sec_now: int = ceili(phase_timer)
		if sec_now != _last_broadcast_sec:
			_last_broadcast_sec = sec_now
			_sync_phase_timer_rpc.rpc(phase_timer)
		if auto_advance and phase_timer <= 0.0:
			_start_active_wave()
		return

	if current_phase == Phase.WAVE_ACTIVE:
		_process_spawning(delta)
		var alive_now: int = _count_alive_enemies() + _spawn_queue.size()
		if alive_now != active_enemies_count:
			active_enemies_count = alive_now
			_sync_phase_rpc.rpc(current_phase, current_wave_index, active_enemies_count)

		if _spawn_queue.is_empty() and _count_alive_enemies() == 0:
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
	if _roguelike_manager != null and not _roguelike_manager.get_pending_offer(sender_id).is_empty():
		return
	_start_active_wave()


func force_start_next_wave_for_test() -> void:
	if NetworkManager.is_host() and (current_phase == Phase.PREPARATION or current_phase == Phase.INTERMISSION):
		_start_active_wave()


const STAGE_HP_CURVE: Array[float] = [1.0, 1.85, 3.20, 5.40, 8.50]

func get_wave_hp_multiplier(wave_idx: int, is_boss: bool = false) -> float:
	var base_w: float = 1.0
	if wave_idx >= 10:
		base_w = 3.70 if is_boss else 3.25
	elif wave_idx == 9:
		base_w = 3.05 if is_boss else 2.70
	elif wave_idx == 8:
		base_w = 2.55 if is_boss else 2.20
	elif wave_idx == 7:
		base_w = 2.00 if is_boss else 1.75
	elif wave_idx == 6:
		base_w = 1.50 if is_boss else 1.35
	var s_idx: int = clampi(current_stage_index - 1, 0, STAGE_HP_CURVE.size() - 1)
	var stage_mult: float = STAGE_HP_CURVE[s_idx]
	return base_w * stage_mult


func get_wave_damage_multiplier(wave_idx: int) -> float:
	var base_d: float = 1.0
	if wave_idx >= 6:
		base_d = clampf(1.0 + 0.09 * float(wave_idx - 5), 1.0, 1.45)
	var stage_mult: float = 1.0 + 0.22 * float(maxi(0, current_stage_index - 1))
	return base_d * stage_mult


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
	if not new_waves.is_empty():
		_waves = new_waves
		if not is_mid_stage:
			_wave_idx_cursor = 0
	if _wave_idx_cursor >= _waves.size():
		_wave_idx_cursor = 0
	_begin_preparation_for_current_wave()


func spawn_single_enemy_server(enemy_data: EnemyData, world_pos: Vector3) -> EnemyBase:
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
	var is_boss_unit: bool = (enemy_data.id == &"enemy_boss")
	enemy.apply_wave_scaling(
		get_wave_hp_multiplier(current_wave_index, is_boss_unit),
		get_wave_damage_multiplier(current_wave_index)
	)
	enemy.position = world_pos
	_enemies_container.add_child(enemy, true)
	active_enemies_count = _count_alive_enemies() + _spawn_queue.size()
	_sync_phase_rpc.rpc(current_phase, current_wave_index, active_enemies_count)
	return enemy


func _begin_preparation_for_current_wave() -> void:
	var wave: WaveData = _waves[_wave_idx_cursor]
	current_wave_index = wave.wave_index
	current_phase = Phase.PREPARATION
	phase_timer = wave.preparation_duration + (5.0 if _is_large_map else 0.0)
	_last_broadcast_sec = ceili(phase_timer)
	active_enemies_count = 0
	_sync_phase_rpc.rpc(current_phase, current_wave_index, 0)
	_sync_phase_timer_rpc.rpc(phase_timer)


func _start_active_wave() -> void:
	var wave: WaveData = _waves[_wave_idx_cursor]
	current_phase = Phase.WAVE_ACTIVE
	phase_timer = 0.0
	_spawn_queue.clear()
	_spawn_timer = 0.0

	var scale: float = 1.0 + float(maxi(0, _player_count_at_start - 1)) * wave.player_count_multiplier_per_extra
	var stage_count_mult: float = 1.0 + 0.18 * float(maxi(0, current_stage_index - 1))
	var stage_delay_mult: float = 1.0 / (1.0 + 0.12 * float(maxi(0, current_stage_index - 1)))
	var delay_mult: float = (1.18 if _is_large_map else 1.0) * stage_delay_mult
	var cursor_idx: int = 0
	for entry: Dictionary in wave.enemy_entries:
		var enemy_id: StringName = entry.get("enemy_id", &"enemy_horde")
		var base_count: int = int(entry.get("count", 4))
		var delay: float = float(entry.get("spawn_delay", 0.8)) * delay_mult
		var scaled_count: int = base_count if enemy_id == &"enemy_boss" else maxi(1, roundi(float(base_count) * scale * stage_count_mult))
		var enemy_res: EnemyData = _load_enemy_data(enemy_id)
		if enemy_res == null:
			continue
		for _i: int in range(scaled_count):
			_spawn_queue.append({"data": enemy_res, "delay": delay, "spawn_idx": cursor_idx})
			cursor_idx += 1

	active_enemies_count = _spawn_queue.size() + _count_alive_enemies()
	_sync_phase_rpc.rpc(current_phase, current_wave_index, active_enemies_count)
	_sync_phase_timer_rpc.rpc(0.0)
	if wave.is_boss_wave:
		_trigger_boss_warning_rpc.rpc(&"enemy_boss")
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_wave_supply_drops"):
		match_world.call("spawn_wave_supply_drops")


func _process_spawning(delta: float) -> void:
	if _spawn_queue.is_empty():
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		var item: Dictionary = _spawn_queue.pop_front()
		var sp_idx: int = posmod(int(item["spawn_idx"]), maxi(1, _spawn_points.size()))
		var pos: Vector3 = _spawn_points[sp_idx] if not _spawn_points.is_empty() else Vector3(0.0, 0.0, -35.0)
		pos += Vector3(randf_range(-1.5, 1.5), 0.0, randf_range(-1.5, 1.5))
		spawn_single_enemy_server(item["data"] as EnemyData, pos)
		_spawn_timer = float(item["delay"])


func _on_current_wave_cleared() -> void:
	var wave: WaveData = _waves[_wave_idx_cursor]
	if _economy_manager != null:
		_economy_manager.award_wave_bonus_to_all(wave.completion_scrap_bonus)

	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("revive_waiting_players_for_new_round"):
		match_world.call("revive_waiting_players_for_new_round")

	wave_cleared.emit(wave.wave_index)

	if wave.grants_card_reward and _roguelike_manager != null:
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
		current_phase = Phase.INTERMISSION
		phase_timer = _waves[_wave_idx_cursor].preparation_duration + (5.0 if _is_large_map else 0.0)
		_last_broadcast_sec = ceili(phase_timer)
		_sync_phase_rpc.rpc(current_phase, current_wave_index, 0)
		_sync_phase_timer_rpc.rpc(phase_timer)


func _count_alive_enemies() -> int:
	if _enemies_container == null:
		return 0
	var total: int = 0
	for child: Node in _enemies_container.get_children():
		if not child.is_queued_for_deletion():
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
	EventBus.phase_changed.emit(phase_id, wave_idx, active_enemies)


@rpc("authority", "call_local", "unreliable")
func _sync_phase_timer_rpc(seconds_left: float) -> void:
	phase_timer = seconds_left
	EventBus.phase_timer_updated.emit(seconds_left)


@rpc("authority", "call_local", "reliable")
func _trigger_boss_warning_rpc(boss_id: StringName) -> void:
	EventBus.boss_warning_triggered.emit(boss_id)
