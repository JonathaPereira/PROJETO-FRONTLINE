class_name MatchWorld
extends Node3D
## Cena principal de partida cooperativa (1 a 4 jogadores) com Host Autoritativo.

const PLAYER_SCENE: PackedScene = preload("res://src/systems/player/player_soldier.tscn")
const MINE_SCENE: PackedScene = preload("res://src/systems/combat/proximity_mine.tscn")
const SUPPLY_CRATE_SCENE: PackedScene = preload("res://src/systems/loot/supply_crate.tscn")
const STORY_RELAY_SCENE: PackedScene = preload("res://src/systems/mission/story_relay.tscn")
const FLOATING_TEXT_SCRIPT: Script = preload("res://src/systems/combat/floating_text_3d.gd")
const TELEGRAPH_VFX_SCRIPT: Script = preload("res://src/systems/combat/telegraph_zone_vfx.gd")
const HORDE_BIOME_CIRCUIT: Array[StringName] = [
	&"outpost_alpha",
	&"coastal_rig",
	&"dense_forest",
	&"canyon_depot",
	&"lava_caldera",
]
const MAP_DATA_PATHS: Dictionary = {
	&"outpost_alpha": "res://src/data/resources/maps/map_outpost_alpha.tres",
	&"coastal_rig": "res://src/data/resources/maps/map_coastal_rig.tres",
	&"dense_forest": "res://src/data/resources/maps/map_dense_forest.tres",
	&"canyon_depot": "res://src/data/resources/maps/map_canyon_depot.tres",
	&"lava_caldera": "res://src/data/resources/maps/map_lava_caldera.tres",
}
const MAP_DISPLAY_NAMES: Dictionary = {
	&"outpost_alpha": "Posto Avançado Alfa",
	&"coastal_rig": "Estação Oceânica",
	&"dense_forest": "Floresta de Fronteira",
	&"canyon_depot": "Fortaleza do Cânion",
	&"lava_caldera": "Caldeira Vulcânica",
}

@export var map_data: MapData = preload("res://src/data/resources/maps/map_outpost_alpha.tres")

signal return_to_lobby_requested

@onready var map_root: OutpostAlphaMap = $MapRoot/OutpostAlphaMap
@onready var core_machine: CoreMachine = $CoreMachine
@onready var players_container: Node3D = $PlayersContainer
@onready var enemies_container: Node3D = $EnemiesContainer
@onready var structures_container: Node3D = $StructuresContainer
@onready var projectiles_container: Node3D = $ProjectilesContainer
@onready var effects_container: Node3D = $EffectsContainer
@onready var loot_container: Node3D = $LootContainer

@onready var nav_validator: NavigationValidator = $MatchSystems/NavigationValidator
@onready var economy_manager: EconomyManager = $MatchSystems/EconomyManager
@onready var score_manager: ScoreManager = $MatchSystems/ScoreManager
@onready var building_manager: BuildingManager = $MatchSystems/BuildingManager
@onready var wave_director: WaveDirector = $MatchSystems/WaveDirector
@onready var mission_manager: MissionManager = $MatchSystems/MissionManager
@onready var roguelike_manager: RoguelikeManager = $MatchSystems/RoguelikeManager
@onready var hud_ui: HUDUI = $HUDRoot/HUDUI

var selected_map_id: StringName = &"outpost_alpha"
var story_mission_index: int = 0
var _color_cursor: int = 0
var _next_mine_uid: int = 1
var _next_loot_uid: int = 1
var _supply_cursor: int = 0
var _story_relays_total: int = 0
var _story_relays_done: int = 0
var _story_mission_def: Dictionary = {}
var _active_portal: StagePortal = null
var _pending_portal_next_map: StringName = &"coastal_rig"
var _pending_portal_mid_stage: bool = false
var _is_transitioning_stage: bool = false


func _ready() -> void:
	add_to_group(&"match_world")
	_wire_systems()

	if hud_ui != null:
		hud_ui.bind_match_world(self)
		hud_ui.return_to_lobby_pressed.connect(func() -> void: return_to_lobby_requested.emit())

	if NetworkManager.is_host():
		_initialize_host_match()
		if not NetworkManager.peer_unregistered.is_connected(_on_peer_unregistered):
			NetworkManager.peer_unregistered.connect(_on_peer_unregistered)
		if not EventBus.card_selected.is_connected(_on_host_card_selected):
			EventBus.card_selected.connect(_on_host_card_selected)


func _wire_systems() -> void:
	if story_mission_index > 0:
		_story_mission_def = StoryMissionCatalog.get_mission(story_mission_index)
		if not _story_mission_def.is_empty():
			selected_map_id = _story_mission_def.get("map_id", &"outpost_alpha")

	if MAP_DATA_PATHS.has(selected_map_id):
		var loaded_map := load(str(MAP_DATA_PATHS[selected_map_id])) as MapData
		if loaded_map != null:
			map_data = loaded_map.duplicate() as MapData
	elif map_data != null:
		map_data = map_data.duplicate() as MapData

	if map_root != null and map_root.layout_variant != selected_map_id:
		map_root.apply_layout_variant(selected_map_id)

	if story_mission_index > 0 and not _story_mission_def.is_empty() and map_data != null:
		var allowed_waves: Array = _story_mission_def.get("wave_indices", [])
		if not allowed_waves.is_empty():
			var filtered: Array[WaveData] = []
			for w: WaveData in map_data.waves:
				if w != null and (allowed_waves.has(w.wave_index) or allowed_waves.has(float(w.wave_index))):
					filtered.append(w)
			if not filtered.is_empty():
				map_data.waves = filtered

	if map_root != null and nav_validator != null:
		nav_validator.initialize(map_root.static_obstacle_rects, map_root.core_spawn_position, map_root.map_half_extent)

	if core_machine != null and map_data != null:
		core_machine.global_position = map_root.core_spawn_position if map_root != null else Vector3.ZERO
		core_machine.initialize_from_map_data(map_data)

	if building_manager != null:
		building_manager.setup_references(economy_manager, score_manager, nav_validator, structures_container, map_root)

	if wave_director != null and map_root != null:
		wave_director.stage_portal_enabled = (story_mission_index == 0)
		wave_director.setup(map_data, map_root.enemy_spawn_points, enemies_container, economy_manager, roguelike_manager)
		if not wave_director.stage_portal_requested.is_connected(_on_stage_portal_requested):
			wave_director.stage_portal_requested.connect(_on_stage_portal_requested)

	if mission_manager != null:
		mission_manager.setup(core_machine, wave_director, score_manager)
		if not mission_manager.match_ended.is_connected(_on_match_ended_story):
			mission_manager.match_ended.connect(_on_match_ended_story)


func _on_host_card_selected(peer_id: int, _card_id: StringName) -> void:
	if not NetworkManager.is_host():
		return
	var p := players_container.get_node_or_null("Player_%d" % peer_id) as PlayerSoldier
	if p != null:
		p.refresh_roguelike_stats()
	if core_machine != null and roguelike_manager != null:
		core_machine.refresh_team_modifiers(roguelike_manager)
	if score_manager != null:
		score_manager.refresh_scoreboard()


func _initialize_host_match() -> void:
	var peers: Array = NetworkManager.connected_peers.keys()
	peers.sort()
	if peers.is_empty():
		peers = [1]

	for pid_variant: Variant in peers:
		var pid: int = int(pid_variant)
		_spawn_player_for_peer(pid)

	spawn_wave_supply_drops()
	_spawn_story_relays_if_needed()
	wave_director.start_waves(peers.size())


func _spawn_player_for_peer(peer_id: int) -> void:
	if not NetworkManager.is_host() or players_container == null:
		return
	var node_name: String = "Player_%d" % peer_id
	if players_container.has_node(node_name):
		return

	var player := PLAYER_SCENE.instantiate() as PlayerSoldier
	player.name = node_name

	var sp_idx: int = posmod(_color_cursor, map_root.player_spawn_points.size())
	var spawn_pos: Vector3 = map_root.player_spawn_points[sp_idx]
	var p_name: String = NetworkManager.get_player_name(peer_id)

	player.position = spawn_pos
	player.setup_identity(peer_id, _color_cursor, p_name)
	_color_cursor += 1
	players_container.add_child(player, true)

	var start_scrap: int = map_data.starting_scrap_per_player if map_data != null else 160
	if roguelike_manager != null:
		roguelike_manager.ensure_player_container(peer_id)
	economy_manager.init_player(peer_id, start_scrap)
	score_manager.register_player(peer_id, p_name, player.color_index)


func _on_peer_unregistered(peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	var node_name: String = "Player_%d" % peer_id
	var player_node := players_container.get_node_or_null(node_name)
	if player_node != null:
		player_node.queue_free()
	economy_manager.remove_player(peer_id)
	score_manager.unregister_player(peer_id)


func spawn_projectile_server(
	origin: Vector3,
	dir: Vector3,
	speed: float,
	damage: float,
	max_range: float,
	is_ally: bool,
	owner_peer_id: int,
	source_type: StringName,
	aoe_radius: float = 0.0,
	pierce_count: int = 0,
	visual_style: StringName = &"bullet",
	apply_burn: bool = false,
	apply_shock: bool = false,
	apply_slow: bool = false
) -> void:
	if not NetworkManager.is_host():
		return
	_spawn_projectile_rpc.rpc(
		origin, dir, speed, damage, max_range, is_ally, owner_peer_id, source_type,
		aoe_radius, pierce_count, visual_style, apply_burn, apply_shock, apply_slow
	)


func try_trigger_thermal_shock(world_pos: Vector3, attacker_peer_id: int) -> bool:
	if not NetworkManager.is_host() or roguelike_manager == null:
		return false
	if not roguelike_manager.player_has_tag(attacker_peer_id, &"synergy_thermal_shock"):
		return false
	_detonate_synergy_aoe(world_pos, 4.5, 85.0, attacker_peer_id, &"synergy_thermal", Color(1.0, 0.45, 0.15, 0.85))
	spawn_floating_text_server(world_pos, "CHOQUE TÉRMICO!", Color(1.0, 0.60, 0.20))
	return true


func try_trigger_arc_overload(world_pos: Vector3, attacker_peer_id: int) -> void:
	if not NetworkManager.is_host() or roguelike_manager == null:
		return
	if not roguelike_manager.player_has_tag(attacker_peer_id, &"synergy_arc_overload"):
		return
	_detonate_synergy_aoe(world_pos, 5.0, 65.0, attacker_peer_id, &"synergy_arc", Color(0.28, 0.90, 1.0, 0.85))
	spawn_floating_text_server(world_pos, "ARCO VOLTAICO!", Color(0.30, 0.92, 1.0))


func try_trigger_volatile_kill(world_pos: Vector3, attacker_peer_id: int) -> void:
	if not NetworkManager.is_host() or roguelike_manager == null:
		return
	if not roguelike_manager.player_has_tag(attacker_peer_id, &"volatile_kills"):
		return
	_detonate_synergy_aoe(world_pos, 3.4, 28.0, attacker_peer_id, &"volatile", Color(1.0, 0.35, 0.15, 0.7))


func _detonate_synergy_aoe(
	center_pos: Vector3,
	radius: float,
	dmg: float,
	attacker_peer_id: int,
	source_type: StringName,
	vfx_color: Color
) -> void:
	for node: Node in get_tree().get_nodes_in_group(&"enemies").duplicate():
		var enemy := node as EnemyBase
		if enemy == null or not is_instance_valid(enemy) or enemy.health <= 0.0:
			continue
		if Vector2(enemy.global_position.x - center_pos.x, enemy.global_position.z - center_pos.z).length() <= radius:
			enemy.apply_damage(dmg, attacker_peer_id, source_type)
	_spawn_explosion_vfx_rpc.rpc(center_pos, radius, vfx_color)


func spawn_mine_server(owner_peer_id: int, world_pos: Vector3, equip_data: EquipmentData) -> ProximityMine:
	if not NetworkManager.is_host() or structures_container == null:
		return null
	var mine := MINE_SCENE.instantiate() as ProximityMine
	var uid: int = _next_mine_uid
	_next_mine_uid += 1
	mine.name = "Mine_%d" % uid
	mine.position = world_pos
	var rad: float = equip_data.effect_radius if equip_data != null else 4.5
	var pwr: float = equip_data.effect_power if equip_data != null else 115.0
	mine.setup_mine(owner_peer_id, rad, pwr)
	structures_container.add_child(mine, true)
	return mine


func spawn_floating_text_server(world_pos: Vector3, text_value: String, color: Color) -> void:
	if not NetworkManager.is_host():
		return
	_spawn_floating_text_rpc.rpc(world_pos, text_value, color)


func spawn_wave_supply_drops() -> void:
	if not NetworkManager.is_host() or loot_container == null or map_root == null:
		return
	if loot_container.get_child_count() >= 3 or map_root.supply_drop_positions.is_empty():
		return
	for _attempt: int in range(map_root.supply_drop_positions.size()):
		var candidate: Vector3 = map_root.supply_drop_positions[posmod(_supply_cursor, map_root.supply_drop_positions.size())]
		_supply_cursor += 1
		var occupied: bool = false
		for child: Node in loot_container.get_children():
			var c3d := child as Node3D
			if c3d != null and c3d.position.distance_to(candidate) < 3.0:
				occupied = true
				break
		if not occupied:
			spawn_supply_crate_server(candidate)
			return


func spawn_supply_crate_server(world_pos: Vector3, scrap_amount: int = 30, heal_amount: float = 40.0) -> SupplyCrate:
	if not NetworkManager.is_host() or loot_container == null:
		return null
	var crate := SUPPLY_CRATE_SCENE.instantiate() as SupplyCrate
	crate.name = "SupplyCrate_%d" % _next_loot_uid
	_next_loot_uid += 1
	crate.position = Vector3(world_pos.x, 0.0, world_pos.z)
	crate.scrap_amount = scrap_amount
	crate.heal_amount = heal_amount
	loot_container.add_child(crate, true)
	return crate


func on_supply_crate_collected(crate: SupplyCrate, collector_peer_id: int) -> void:
	if not NetworkManager.is_host() or crate == null:
		return
	var p := players_container.get_node_or_null("Player_%d" % collector_peer_id) as PlayerSoldier
	var healed: float = 0.0
	if p != null:
		healed = p.heal_health(crate.heal_amount)
	if economy_manager != null:
		economy_manager.award_scrap(collector_peer_id, crate.scrap_amount, &"supply_crate", Vector3.ZERO)
	spawn_floating_text_server(
		crate.global_position,
		"+%d SUC / +%.0f HP" % [crate.scrap_amount, healed],
		Color(1.0, 0.88, 0.25)
	)
	if _is_peer_reachable(collector_peer_id):
		_notify_pickup_sfx_rpc.rpc_id(collector_peer_id)


func spawn_telegraphed_strike_server(center_pos: Vector3, radius: float, telegraph_time: float, damage: float) -> void:
	if not NetworkManager.is_host():
		return
	_spawn_telegraph_vfx_rpc.rpc(center_pos, radius, telegraph_time)
	_execute_telegraphed_strike_after_delay(center_pos, radius, telegraph_time, damage)


func _execute_telegraphed_strike_after_delay(center_pos: Vector3, radius: float, delay: float, damage: float) -> void:
	await get_tree().create_timer(delay).timeout
	if not is_inside_tree() or not NetworkManager.is_host():
		return
	for node: Node in get_tree().get_nodes_in_group(&"players").duplicate():
		var p := node as PlayerSoldier
		if p != null and is_instance_valid(p) and p.life_state == PlayerSoldier.LifeState.ALIVE:
			if Vector2(p.global_position.x - center_pos.x, p.global_position.z - center_pos.z).length() <= radius:
				p.apply_damage(damage, 0, &"boss_strike")
	for node: Node in get_tree().get_nodes_in_group(&"structures").duplicate():
		var s := node as DefenseStructure
		if s != null and is_instance_valid(s) and s.health > 0.0:
			if Vector2(s.global_position.x - center_pos.x, s.global_position.z - center_pos.z).length() <= radius:
				s.apply_damage(damage * 1.35, 0, &"boss_strike")
	if core_machine != null and core_machine.core_state != CoreMachine.CoreState.DESTROYED:
		if Vector2(core_machine.global_position.x - center_pos.x, core_machine.global_position.z - center_pos.z).length() <= radius + 2.0:
			core_machine.apply_damage(damage, 0, &"boss_strike")
	_spawn_explosion_vfx_rpc.rpc(center_pos, radius, Color(1.0, 0.28, 0.14, 0.85))


func on_damage_dealt(attacker_peer_id: int, amount: float, source_type: StringName) -> void:
	if not NetworkManager.is_host() or attacker_peer_id <= 0:
		return
	score_manager.record_damage(attacker_peer_id, amount, source_type)
	if source_type == &"weapon" and _is_peer_reachable(attacker_peer_id):
		_notify_hit_marker_rpc.rpc_id(attacker_peer_id, false)


func on_enemy_killed(
	enemy: EnemyBase,
	killer_peer_id: int,
	contributors: Dictionary,
	source_type: StringName
) -> void:
	if not NetworkManager.is_host() or enemy == null:
		return
	var scrap_reward: int = enemy.enemy_data.scrap_reward if enemy.enemy_data != null else 15
	# Abates passivos por torreta rendem 55% de sucata para incentivar combate ativo dos jogadores (DEC-013)
	if source_type == &"turret":
		scrap_reward = maxi(4, roundi(float(scrap_reward) * 0.55))
	var score_reward: int = enemy.enemy_data.score_reward if enemy.enemy_data != null else 100
	var eid: StringName = enemy.enemy_data.id if enemy.enemy_data != null else &"enemy_horde"
	economy_manager.award_kill_and_assists(killer_peer_id, contributors, scrap_reward, enemy.global_position)
	score_manager.record_kill_and_assists(killer_peer_id, contributors, score_reward, source_type)
	_spawn_enemy_death_vfx_rpc.rpc(enemy.global_position, eid)
	if killer_peer_id > 0 and _is_peer_reachable(killer_peer_id):
		_notify_hit_marker_rpc.rpc_id(killer_peer_id, true)


func _is_peer_reachable(peer_id: int) -> bool:
	return NetworkManager.is_peer_ready(peer_id)


func on_structure_repaired(peer_id: int, repaired_hp: float, grant_scrap_chunk: bool, world_pos: Vector3) -> void:
	if not NetworkManager.is_host():
		return
	score_manager.record_repair(peer_id, repaired_hp, grant_scrap_chunk)
	if grant_scrap_chunk:
		economy_manager.award_scrap(peer_id, EconomyManager.REPAIR_SCRAP_REWARD, &"repair", world_pos)


func on_player_revived(reviver_peer_id: int, _revived_peer_id: int, world_pos: Vector3) -> void:
	if not NetworkManager.is_host():
		return
	score_manager.record_revive(reviver_peer_id)
	economy_manager.award_scrap(reviver_peer_id, 20, &"revive_ally", world_pos)


func on_structure_destroyed(structure: DefenseStructure) -> void:
	if building_manager != null:
		building_manager.on_structure_destroyed_server(structure)


func revive_waiting_players_for_new_round() -> void:
	if not NetworkManager.is_host():
		return
	var idx: int = 0
	for node: Node in players_container.get_children():
		var p := node as PlayerSoldier
		if p != null and p.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
			var sp: Vector3 = map_root.player_spawn_points[posmod(idx, map_root.player_spawn_points.size())]
			p.revive_for_new_round(sp)
			idx += 1


func get_spectator_focus_position() -> Vector3:
	for node: Node in players_container.get_children():
		var p := node as PlayerSoldier
		if p != null and p.life_state == PlayerSoldier.LifeState.ALIVE:
			return p.global_position
	return core_machine.global_position if core_machine != null else Vector3.ZERO


func get_local_player() -> PlayerSoldier:
	var local_id: int = NetworkManager.get_local_peer_id()
	return players_container.get_node_or_null("Player_%d" % local_id) as PlayerSoldier


@rpc("authority", "call_local", "unreliable")
func _spawn_projectile_rpc(
	origin: Vector3,
	dir: Vector3,
	speed: float,
	damage: float,
	max_range: float,
	is_ally: bool,
	owner_peer_id: int,
	source_type: StringName,
	aoe_radius: float,
	pierce_count: int,
	visual_style: StringName,
	apply_burn: bool = false,
	apply_shock: bool = false,
	apply_slow: bool = false
) -> void:
	if projectiles_container == null:
		return
	var proj := Projectile.new()
	projectiles_container.add_child(proj)
	proj.setup(
		origin, dir, speed, damage, max_range, is_ally, owner_peer_id, source_type,
		aoe_radius, pierce_count, visual_style, apply_burn, apply_shock, apply_slow
	)


@rpc("authority", "call_local", "unreliable")
func _spawn_explosion_vfx_rpc(world_pos: Vector3, radius: float, color: Color) -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	AudioManager.play_sfx_3d(&"explosion", world_pos, 0.08)
	var vfx := ExplosionVFX.new()
	effects_container.add_child(vfx)
	vfx.setup(world_pos, radius, color, 0.35)


@rpc("authority", "call_local", "unreliable")
func _spawn_enemy_death_vfx_rpc(world_pos: Vector3, enemy_id: StringName) -> void:
	if enemy_id == &"enemy_boss":
		EventBus.boss_defeated.emit(enemy_id)
		var still_has_boss: bool = false
		if is_inside_tree():
			for b_node: Node in get_tree().get_nodes_in_group(&"bosses"):
				var eb := b_node as EnemyBoss
				if eb != null and is_instance_valid(eb) and eb.health > 0.0:
					still_has_boss = true
					break
		if not still_has_boss and not DisplayServer.get_name().to_lower().contains("headless"):
			AudioManager.play_music(&"combat")
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var death_vfx := EnemyDeathVFX.new()
	effects_container.add_child(death_vfx)
	death_vfx.setup(world_pos, enemy_id, get_local_player())


@rpc("authority", "call_local", "unreliable")
func _spawn_telegraph_vfx_rpc(world_pos: Vector3, radius: float, telegraph_time: float) -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var tele := TELEGRAPH_VFX_SCRIPT.new() as TelegraphZoneVFX
	effects_container.add_child(tele)
	tele.setup(world_pos, radius, telegraph_time)


@rpc("authority", "call_local", "unreliable")
func _notify_hit_marker_rpc(is_kill: bool) -> void:
	EventBus.local_hit_confirmed.emit(is_kill)
	AudioManager.play_sfx(&"hit_marker", 0.06)


@rpc("authority", "call_local", "unreliable")
func _notify_pickup_sfx_rpc() -> void:
	AudioManager.play_sfx(&"pickup_scrap", 0.04)


@rpc("authority", "call_local", "unreliable")
func _spawn_floating_text_rpc(world_pos: Vector3, text_value: String, color: Color) -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var label := FLOATING_TEXT_SCRIPT.new() as FloatingText3D
	effects_container.add_child(label)
	label.setup(world_pos, text_value, color)


func _spawn_story_relays_if_needed() -> void:
	if not NetworkManager.is_host() or story_mission_index <= 0 or _story_mission_def.is_empty():
		return
	var relay_pts: Array = _story_mission_def.get("relay_positions", [])
	_story_relays_total = relay_pts.size()
	_story_relays_done = 0
	for i: int in range(relay_pts.size()):
		if loot_container == null:
			break
		var relay := STORY_RELAY_SCENE.instantiate() as StoryRelay
		relay.name = "StoryRelay_%d" % (i + 1)
		relay.relay_index = i + 1
		relay.position = relay_pts[i] as Vector3
		relay.relay_activated.connect(_on_story_relay_activated)
		loot_container.add_child(relay, true)

	var intro_spk: String = str(_story_mission_def.get("intro_speaker", "Comando"))
	var intro_msg: String = str(_story_mission_def.get("intro_radio", ""))
	if not intro_msg.is_empty():
		_broadcast_radio_rpc.rpc(intro_spk, intro_msg)
	_update_story_objective_banner()


func _on_story_relay_activated(relay: StoryRelay, peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	_story_relays_done += 1
	if economy_manager != null:
		economy_manager.award_scrap(peer_id, StoryRelay.REWARD_SCRAP, &"story_relay", relay.global_position)
	spawn_floating_text_server(relay.global_position + Vector3(0.0, 1.5, 0.0), "RELÉ ATIVADO +%d SUC!" % StoryRelay.REWARD_SCRAP, Color(0.20, 0.92, 1.0))
	if _story_relays_done >= _story_relays_total and _story_relays_total > 0:
		var spk: String = str(_story_mission_def.get("intro_speaker", "Comando"))
		var done_msg: String = str(_story_mission_def.get("relay_done_radio", "Relés ativados!"))
		_broadcast_radio_rpc.rpc(spk, done_msg)
	_update_story_objective_banner()


func _update_story_objective_banner() -> void:
	if story_mission_index <= 0 or _story_mission_def.is_empty():
		return
	var title: String = str(_story_mission_def.get("title", "Campanha"))
	var relay_txt: String = " | Relés: %d/%d" % [_story_relays_done, _story_relays_total] if _story_relays_total > 0 else ""
	_broadcast_story_objective_rpc.rpc("%s%s" % [title, relay_txt])


func _on_match_ended_story(victory: bool, _reason: StringName, _board: Array[Dictionary]) -> void:
	if victory and story_mission_index > 0:
		SaveManager.record_story_mission_victory(story_mission_index)


@rpc("authority", "call_local", "reliable")
func _broadcast_radio_rpc(speaker: String, msg: String) -> void:
	EventBus.radio_transmission_received.emit(speaker, msg)


@rpc("authority", "call_local", "reliable")
func _broadcast_story_objective_rpc(summary: String) -> void:
	EventBus.story_objective_updated.emit(summary)


func _get_next_circuit_map_id() -> StringName:
	var idx: int = HORDE_BIOME_CIRCUIT.find(selected_map_id)
	if idx < 0:
		return &"coastal_rig"
	return HORDE_BIOME_CIRCUIT[(idx + 1) % HORDE_BIOME_CIRCUIT.size()]


func spawn_stage_portal_for_test(target_map_id: StringName = &"") -> StagePortal:
	if not NetworkManager.is_host():
		return null
	var next_id: StringName = target_map_id if not target_map_id.is_empty() else _get_next_circuit_map_id()
	_pending_portal_next_map = next_id
	_pending_portal_mid_stage = true
	var portal_pos := Vector3(0.0, 0.0, 7.2)
	var next_name: String = str(MAP_DISPLAY_NAMES.get(next_id, "Próximo Setor"))
	_spawn_stage_portal_rpc.rpc(portal_pos, String(next_id), next_name)
	return _active_portal


func _on_stage_portal_requested(_completed_stage_idx: int, is_mid_stage: bool) -> void:
	if not NetworkManager.is_host() or _is_transitioning_stage:
		return
	var next_id: StringName = _get_next_circuit_map_id()
	_pending_portal_next_map = next_id
	_pending_portal_mid_stage = is_mid_stage
	var portal_pos := Vector3(0.0, 0.0, 7.2)
	var next_name: String = str(MAP_DISPLAY_NAMES.get(next_id, "Próximo Setor"))
	_spawn_stage_portal_rpc.rpc(portal_pos, String(next_id), next_name)


@rpc("authority", "call_local", "reliable")
func _spawn_stage_portal_rpc(portal_pos: Vector3, next_map_id_str: String, next_map_name: String) -> void:
	if _active_portal != null and is_instance_valid(_active_portal):
		_active_portal.queue_free()
		_active_portal = null
	var portal := StagePortal.new()
	portal.name = "StagePortal"
	portal.setup(portal_pos, StringName(next_map_id_str), next_map_name)
	if NetworkManager.is_host():
		portal.portal_activated.connect(_on_portal_activated)
	add_child(portal)
	_active_portal = portal
	EventBus.stage_portal_spawned.emit(portal_pos, next_map_name)


func _on_portal_activated() -> void:
	if not NetworkManager.is_host() or _is_transitioning_stage:
		return
	_begin_stage_transition_sequence(_pending_portal_next_map, _pending_portal_mid_stage)


func trigger_stage_transition_for_test(target_map_id: StringName = &"") -> void:
	if not NetworkManager.is_host():
		return
	var next_id: StringName = target_map_id if not target_map_id.is_empty() else _get_next_circuit_map_id()
	_begin_stage_transition_sequence(next_id, true)


func _begin_stage_transition_sequence(next_map_id: StringName, is_mid_stage: bool) -> void:
	if not NetworkManager.is_host() or _is_transitioning_stage:
		return
	_is_transitioning_stage = true
	var next_stage_num: int = wave_director.current_stage_index + 1 if wave_director != null else 2
	var next_name: String = str(MAP_DISPLAY_NAMES.get(next_map_id, "Novo Setor"))
	_play_stage_warp_rpc.rpc(String(next_map_id), next_name, next_stage_num)

	var delay_s: float = 0.05 if DisplayServer.get_name().to_lower().contains("headless") else 1.35
	await get_tree().create_timer(delay_s).timeout
	if not is_inside_tree():
		return

	if building_manager != null:
		building_manager.refund_and_clear_all_structures_for_stage_transition(120)
	_clear_dynamic_entities_for_stage_swap()

	_apply_biome_swap_rpc.rpc(String(next_map_id), next_stage_num)

	# Reposiciona jogadores e restaura CORE/HP mantendo cartas, carteira e placar
	if map_root != null:
		var idx: int = 0
		for node: Node in players_container.get_children():
			var p := node as PlayerSoldier
			if p == null:
				continue
			var sp: Vector3 = map_root.player_spawn_points[posmod(idx, map_root.player_spawn_points.size())]
			idx += 1
			if p.life_state != PlayerSoldier.LifeState.ALIVE:
				p.revive_for_new_round(sp)
			else:
				p.global_position = sp
				p.velocity = Vector3.ZERO
				p.heal_health(p.max_health * 0.50)

	if core_machine != null and map_data != null:
		core_machine.initialize_from_map_data(map_data)
		if roguelike_manager != null:
			core_machine.refresh_team_modifiers(roguelike_manager)

	if wave_director != null and map_root != null and map_data != null:
		var is_large: bool = (next_map_id == &"canyon_depot")
		wave_director.resume_after_stage_portal(map_data.waves, map_root.enemy_spawn_points, is_mid_stage, next_stage_num, is_large)
	spawn_wave_supply_drops()
	_is_transitioning_stage = false


func _clear_dynamic_entities_for_stage_swap() -> void:
	for container: Node in [enemies_container, projectiles_container, loot_container]:
		if container == null:
			continue
		for child: Node in container.get_children():
			child.queue_free()


@rpc("authority", "call_local", "reliable")
func _play_stage_warp_rpc(next_map_id_str: String, next_map_name: String, stage_num: int) -> void:
	if _active_portal != null and is_instance_valid(_active_portal):
		_active_portal.play_warp_surge()
	var lp: PlayerSoldier = get_local_player()
	if lp != null:
		lp.add_camera_trauma(0.35)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		AudioManager.play_sfx(&"card_pick", 0.0)
	EventBus.stage_transition_started.emit(StringName(next_map_id_str), next_map_name, stage_num)


@rpc("authority", "call_local", "reliable")
func _apply_biome_swap_rpc(next_map_id_str: String, _stage_num: int) -> void:
	var next_id := StringName(next_map_id_str)
	selected_map_id = next_id
	if MAP_DATA_PATHS.has(next_id):
		var loaded_map := load(str(MAP_DATA_PATHS[next_id])) as MapData
		if loaded_map != null:
			map_data = loaded_map.duplicate() as MapData
	if _active_portal != null and is_instance_valid(_active_portal):
		_active_portal.queue_free()
		_active_portal = null
	if map_root != null:
		map_root.apply_layout_variant(next_id)
		if nav_validator != null:
			nav_validator.initialize(map_root.static_obstacle_rects, map_root.core_spawn_position, map_root.map_half_extent)
	if not NetworkManager.is_host() and projectiles_container != null:
		for child: Node in projectiles_container.get_children():
			child.queue_free()
