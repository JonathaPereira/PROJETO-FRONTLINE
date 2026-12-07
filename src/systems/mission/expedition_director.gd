class_name ExpeditionDirector
extends Node
## Progride por encontros, registra recompensas no host e libera a defesa no terminal do reator.

enum Stage { ROUTE, REACTOR_FOUND, DEFENSE }

const CONSOLE_REACH: float = 3.15
const CONSOLE_HOLD: float = 1.10
const EQUIPMENT_COOLDOWN: float = 0.75
const SECTOR_NAMES: Array[String] = ["Análise", "Manutenção", "Contenção"]
const GUARDS: Array = [
	[&"enemy_horde", &"enemy_runner", &"enemy_horde", &"enemy_horde", &"enemy_runner"],
	[&"enemy_brute", &"enemy_runner", &"enemy_horde", &"enemy_horde", &"enemy_artillery", &"enemy_runner"],
	[&"enemy_shieldbearer", &"enemy_leaper", &"enemy_horde", &"enemy_support", &"enemy_runner", &"enemy_brute", &"enemy_horde"],
]
const GUARD_POSITIONS: Array = [
	[Vector3(-10, 0, 26), Vector3(-5, 0, 31), Vector3(-3, 0, 22), Vector3(-14, 0, 24),
		Vector3(-9, 0, 34), Vector3(-3, 0, 29), Vector3(-13, 0, 33), Vector3(-7, 0, 19)],
	[Vector3(-8, 0, -7), Vector3(-8, 0, -12), Vector3(0, 0, -5), Vector3(2, 0, -3),
		Vector3(4, 0, -11), Vector3(1, 0, -13), Vector3(-11, 0, -2), Vector3(5, 0, -9), Vector3(-4, 0, -12)],
	[Vector3(31, 0, -12), Vector3(34, 0, -15), Vector3(36, 0, -5), Vector3(27, 0, -9),
		Vector3(31, 0, 1), Vector3(38, 0, -10), Vector3(35, 0, -18), Vector3(37, 0, 2),
		Vector3(29, 0, -16), Vector3(39, 0, -6)],
]

var stage: int = Stage.ROUTE
var sector: int = 0
var encounter_active: bool = false
var threats: int = 0
var _world: MatchWorld
var _doors: Array[LaboratorySlidingDoor] = []
var _circuit_doors: Array[LaboratorySlidingDoor] = []
var _guards: Array[EnemyBase] = []
var _sector_guards: Array[Array] = []
var _console_holders: Dictionary = {}
var _sample_left: float = 0.0
var _charge_tether_vfx: CoreIgnitionVFX = null
var _last_synced_charge: float = 0.0
var core_ignition_played: bool = false


func setup(world: MatchWorld) -> void:
	_world = world
	for i: int in ExpeditionLaboratory.ENTRY_DOORS.size():
		var door := world.map_root.geometry_root.get_node("IrisGate%d" % i) as LaboratorySlidingDoor
		_doors.append(door)
	for i: int in ExpeditionLaboratory.CIRCUIT_GATES.size():
		var door := world.map_root.geometry_root.get_node_or_null("IrisCircuitGate%d" % i) as LaboratorySlidingDoor
		if door != null:
			_circuit_doors.append(door)
	_apply_progress()


func start_server() -> void:
	if NetworkManager.is_host():
		_world.wave_director.begin_exploration()
		for index: int in SECTOR_NAMES.size():
			_sector_guards.append(_place_sector_guards(index))
		_sync_progress.rpc(Stage.ROUTE, 0, false, 0)


func can_build() -> bool:
	return stage == Stage.DEFENSE


func has_found_core() -> bool:
	return stage != Stage.ROUTE


func _physics_process(delta: float) -> void:
	if _world == null or not NetworkManager.is_host() or _world.mission_manager.is_match_over:
		return
	if stage == Stage.DEFENSE:
		return
	if stage == Stage.REACTOR_FOUND:
		_tick_console(delta)
		return
	_sample_left -= delta
	if _sample_left > 0.0:
		return
	_sample_left = 0.15
	if sector >= SECTOR_NAMES.size():
		if _any_living_in(ExpeditionLaboratory.REACTOR_AREA):
			_sync_progress.rpc(Stage.REACTOR_FOUND, sector, false, 0)
			if not _circuit_doors.is_empty():
				_world._broadcast_radio_rpc.rpc("ÍRIS", "Galeria oeste liberada. A Manutenção agora tem acesso direto ao reator.")
		return
	if not encounter_active:
		if _any_living_in(ExpeditionLaboratory.ENCOUNTER_ROOMS[sector]):
			_start_encounter()
		return
	var alive: int = 0
	for guard: EnemyBase in _guards:
		if is_instance_valid(guard) and guard.health > 0.0 and not guard.is_queued_for_deletion():
			alive += 1
	if alive == 0:
		_clear_encounter()
	elif alive != threats:
		_sync_progress.rpc(stage, sector, true, alive)


func _any_living_in(area: Rect2) -> bool:
	for player: PlayerSoldier in _living_players():
		if area.has_point(Vector2(player.global_position.x, player.global_position.z)):
			return true
	return false


func _living_players() -> Array[PlayerSoldier]:
	var players: Array[PlayerSoldier] = []
	for child: Node in _world.players_container.get_children():
		var player := child as PlayerSoldier
		if player != null and player.life_state == PlayerSoldier.LifeState.ALIVE and not player.is_queued_for_deletion():
			players.append(player)
	return players


func _place_sector_guards(index: int) -> Array[EnemyBase]:
	var placed: Array[EnemyBase] = []
	var roster: Array = GUARDS[index]
	var positions: Array = GUARD_POSITIONS[index]
	var count: int = mini(positions.size(), roster.size() + maxi(0, _world.players_container.get_child_count() - 1))
	for i: int in count:
		var id: StringName = roster[i % roster.size()]
		var data: EnemyData = _world.wave_director._load_enemy_data(id)
		var hp_factor: float = 0.74 if index == 0 else 0.90
		var guard := _world.wave_director.spawn_single_enemy_server(data, positions[i], hp_factor, true, true)
		if guard != null:
			guard.expedition_guard_waiting = true
			placed.append(guard)
	return placed


func _start_encounter() -> void:
	_guards.clear()
	for guard: EnemyBase in _sector_guards[sector]:
		if is_instance_valid(guard) and guard.health > 0.0 and not guard.is_queued_for_deletion():
			guard.expedition_guard_waiting = false
			_guards.append(guard)
	_sync_progress.rpc(stage, sector, true, _guards.size())


func _clear_encounter() -> void:
	var completed: int = sector
	_guards.clear()
	_sync_progress.rpc(stage, completed + 1, false, 0)
	var living: Array[int] = []
	for player: PlayerSoldier in _living_players():
		living.append(player.peer_id)
		if completed == 1:
			player.equipment_cooldown_multiplier = EQUIPMENT_COOLDOWN
		if completed == 2:
			_world.economy_manager.award_scrap(player.peer_id, 90, &"reactor_requisition")
	for i: int in range(completed * 2, completed * 2 + 2):
		_world.spawn_supply_crate_server(ExpeditionLaboratory.SALVAGE[i], 20, 20.0, true)
	match completed:
		0:
			_world.roguelike_manager.offer_elemental_weapon_draft(living, 1)
			_world._broadcast_radio_rpc.rpc("ÍRIS", "Arsenal da Análise liberado. Escolha um armamento elemental.")
		1:
			_world.roguelike_manager.offer_cards_for_wave(living, 2)
			_world._broadcast_radio_rpc.rpc("ÍRIS", "Kit de manutenção recuperado. Granada e mina recarregam em 75% do tempo.")
		2:
			var message: String = "Contenção limpa. Acesso ao reator liberado. Sucata de requisição entregue."
			if not _circuit_doors.is_empty():
				message = "Contenção limpa. Acesse o reator ou use a galeria leste para voltar à Análise."
			_world._broadcast_radio_rpc.rpc("ÍRIS", message)


func _tick_console(delta: float) -> void:
	var max_progress: float = 0.0
	for player: PlayerSoldier in _living_players():
		var pid: int = player.peer_id
		var interacting: bool = player.input_state != null and player.input_state.interact_held
		if not interacting or not can_operate_console(player):
			_console_holders.erase(pid)
			continue
		var held: float = float(_console_holders.get(pid, 0.0)) + delta
		_console_holders[pid] = held
		var prog: float = clampf(held / CONSOLE_HOLD, 0.0, 1.0)
		player.interaction_progress = prog
		max_progress = maxf(max_progress, prog)
		if held < CONSOLE_HOLD:
			continue
		_activate_defense()
		return
	if absf(max_progress - _last_synced_charge) >= 0.04 or (max_progress == 0.0 and _last_synced_charge > 0.0):
		_last_synced_charge = max_progress
		_sync_console_charge_rpc.rpc(max_progress)


func can_operate_console(player: PlayerSoldier) -> bool:
	return stage == Stage.REACTOR_FOUND and player.global_position.distance_squared_to(
		ExpeditionLaboratory.CONSOLE_POSITION) <= CONSOLE_REACH * CONSOLE_REACH


func _activate_defense() -> void:
	_console_holders.clear()
	_last_synced_charge = 0.0
	_sync_console_charge_rpc.rpc(0.0)
	_sync_progress.rpc(Stage.DEFENSE, sector, false, 0)
	_play_core_ignition_rpc.rpc()
	_world.spawn_wave_supply_drops()
	_world.wave_director.start_waves(_world.players_container.get_child_count())
	_world._broadcast_radio_rpc.rpc("ÍRIS", "CORE energizado. Monte a defesa. Contatos nos três acessos do reator.")


@rpc("authority", "call_local", "unreliable")
func _sync_console_charge_rpc(progress: float) -> void:
	if _world == null or _world.core_machine == null:
		return
	_world.core_machine.set_energize_charge(progress)
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _charge_tether_vfx == null and _world.effects_container != null:
		_charge_tether_vfx = CoreIgnitionVFX.new()
		_world.effects_container.add_child(_charge_tether_vfx)
		_charge_tether_vfx.setup_charge_tether(ExpeditionLaboratory.CONSOLE_POSITION, ExpeditionLaboratory.CORE_POSITION)
	if _charge_tether_vfx != null and is_instance_valid(_charge_tether_vfx):
		_charge_tether_vfx.set_charge_progress(progress, ExpeditionLaboratory.CORE_POSITION)
	if progress > 0.15:
		var lp: PlayerSoldier = _world.get_local_player()
		if lp != null:
			lp.add_camera_trauma(0.035 * progress)


@rpc("authority", "call_local", "reliable")
func _play_core_ignition_rpc() -> void:
	core_ignition_played = true
	if _world == null or _world.core_machine == null:
		return
	if _charge_tether_vfx != null and is_instance_valid(_charge_tether_vfx):
		_charge_tether_vfx.visible = false
	_world.core_machine.play_ignition_sequence()
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _world.effects_container != null:
		var burst := CoreIgnitionVFX.new()
		_world.effects_container.add_child(burst)
		burst.setup_ignition_burst(ExpeditionLaboratory.CORE_POSITION)
	AudioManager.play_sfx(&"portal_warp", 0.0)
	AudioManager.play_explosion_at(ExpeditionLaboratory.CORE_POSITION, 8.0)
	var lp: PlayerSoldier = _world.get_local_player()
	if lp != null:
		lp.add_camera_trauma(0.55)
	if _world.hud_ui != null and _world.hud_ui.has_method("_show_alert"):
		_world.hud_ui.call("_show_alert", "⚡ NÚCLEO ÍRIS ENERGIZADO — DEFESA ATIVADA!", FrontlineTheme.ACCENT_CYAN, 3.4)


@rpc("authority", "call_local", "reliable")
func _sync_progress(new_stage: int, new_sector: int, active: bool, remaining: int) -> void:
	stage = new_stage
	sector = new_sector
	encounter_active = active
	threats = remaining
	_apply_progress()


func _apply_progress() -> void:
	if _world == null:
		return
	_world.core_machine.visible = has_found_core()
	_world.core_machine.collision_layer = 16 if has_found_core() else 0
	_world.core_machine.operations_enabled = can_build()
	for i: int in _doors.size():
		_doors[i].access_enabled = i <= sector
	for i: int in _circuit_doors.size():
		_circuit_doors[i].access_enabled = sector >= SECTOR_NAMES.size() if i < 2 else has_found_core()
	var objective: String = "Defenda o CORE pelos três acessos do reator."
	if stage == Stage.REACTOR_FOUND:
		objective = "Energize o CORE no terminal e monte a defesa."
	elif stage == Stage.ROUTE:
		if sector >= SECTOR_NAMES.size():
			objective = "Acesso liberado. Localize a câmara do reator."
		elif encounter_active:
			objective = "Limpe %s • %d ameaças" % [SECTOR_NAMES[sector], threats]
		else:
			objective = "Avance até %s" % SECTOR_NAMES[sector]
	EventBus.story_objective_updated.emit(objective)
	if _world.hud_ui != null:
		_world.hud_ui.refresh_expedition_display()
