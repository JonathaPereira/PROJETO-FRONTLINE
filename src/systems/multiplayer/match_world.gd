class_name MatchWorld
extends Node3D
## Cena principal de partida cooperativa (1 a 4 jogadores) com Host Autoritativo.

const PLAYER_SCENE: PackedScene = preload("res://src/systems/player/player_soldier.tscn")
const MINE_SCENE: PackedScene = preload("res://src/systems/combat/proximity_mine.tscn")
const SUPPLY_CRATE_SCENE: PackedScene = preload("res://src/systems/loot/supply_crate.tscn")
const LAB_SALVAGE_SCENE: PackedScene = preload("res://src/systems/loot/laboratory_salvage.tscn")
const STORY_RELAY_SCENE: PackedScene = preload("res://src/systems/mission/story_relay.tscn")
const EXPLOSIVE_BARREL_SCENE: PackedScene = preload("res://src/systems/combat/explosive_barrel.tscn")
const FLOATING_TEXT_SCRIPT: Script = preload("res://src/systems/combat/floating_text_3d.gd")
const TELEGRAPH_VFX_SCRIPT: Script = preload("res://src/systems/combat/telegraph_zone_vfx.gd")
const SPAWN_ARRIVAL_VFX_SCRIPT: Script = preload("res://src/systems/combat/spawn_arrival_vfx.gd")
const HORDE_BIOME_CIRCUIT: Array[StringName] = [
	&"outpost_alpha",
	&"coastal_rig",
	&"canyon_depot",
	&"lava_caldera",
]
const MAP_DATA_PATHS: Dictionary = {
	&"outpost_alpha": "res://src/data/resources/maps/map_outpost_alpha.tres",
	&"coastal_rig": "res://src/data/resources/maps/map_coastal_rig.tres",
	&"dense_forest": "res://src/data/resources/maps/map_dense_forest.tres",
	&"canyon_depot": "res://src/data/resources/maps/map_canyon_depot.tres",
	&"lava_caldera": "res://src/data/resources/maps/map_lava_caldera.tres",
	&"frontier_valley": "res://src/data/resources/maps/map_frontier_valley.tres",
	&"subterranean_bunker": "res://src/data/resources/maps/map_subterranean_bunker.tres",
	CircularLaboratoryBuilder.MAP_ID: "res://src/data/resources/maps/map_circular_laboratory.tres",
	ExpeditionLaboratory.MAP_ID: "res://src/data/resources/maps/map_iris_expedition.tres",
	BunkerWoods.MAP_ID: "res://src/data/resources/maps/map_bunker_woods.tres",
}
const MAP_DISPLAY_NAMES: Dictionary = {
	&"outpost_alpha": "Posto Avançado Alfa",
	&"coastal_rig": "Estação Oceânica",
	&"dense_forest": "Floresta de Fronteira",
	&"canyon_depot": "Fortaleza do Cânion",
	&"lava_caldera": "Caldeira Vulcânica",
	&"frontier_valley": "Setor Fronteira — Vale Industrial",
	&"subterranean_bunker": "Complexo Subterrâneo — Bunker Alfa",
	CircularLaboratoryBuilder.MAP_ID: "Laboratório Anelar",
	ExpeditionLaboratory.MAP_ID: "Expedição — Setor Íris",
	BunkerWoods.MAP_ID: "Bosque do Bunker",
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
@onready var props_container: Node3D = $PropsContainer

@onready var nav_validator: NavigationValidator = $MatchSystems/NavigationValidator
@onready var economy_manager: EconomyManager = $MatchSystems/EconomyManager
@onready var score_manager: ScoreManager = $MatchSystems/ScoreManager
@onready var building_manager: BuildingManager = $MatchSystems/BuildingManager
@onready var wave_director: WaveDirector = $MatchSystems/WaveDirector
@onready var mission_manager: MissionManager = $MatchSystems/MissionManager
@onready var roguelike_manager: RoguelikeManager = $MatchSystems/RoguelikeManager
@onready var field_objectives: FieldObjectiveManager = $MatchSystems/FieldObjectiveManager
@onready var hud_ui: HUDUI = $HUDRoot/HUDUI

var selected_map_id: StringName = &"outpost_alpha"
var story_mission_index: int = 0
var expedition: ExpeditionDirector
var _color_cursor: int = 0
var _next_mine_uid: int = 1
var _next_loot_uid: int = 1
var _next_barrel_uid: int = 1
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
	field_objectives.setup(self)
	AudioManager.set_active_biome_music(selected_map_id)

	if hud_ui != null:
		hud_ui.bind_match_world(self)
		hud_ui.return_to_lobby_pressed.connect(func() -> void: return_to_lobby_requested.emit())

	if selected_map_id == ExpeditionLaboratory.MAP_ID:
		expedition = ExpeditionDirector.new()
		expedition.name = "Expedition"
		add_child(expedition)
		expedition.setup(self)

	if NetworkManager.is_host():
		_initialize_host_match()
		if not NetworkManager.peer_unregistered.is_connected(_on_peer_unregistered):
			NetworkManager.peer_unregistered.connect(_on_peer_unregistered)
		if not EventBus.card_selected.is_connected(_on_host_card_selected):
			EventBus.card_selected.connect(_on_host_card_selected)
	call_deferred("sync_interior_roof_for_local_camera")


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
		var walkable_regions: Array[Rect2i] = []
		if selected_map_id == ExpeditionLaboratory.MAP_ID:
			walkable_regions = map_root.expedition_decks
		nav_validator.initialize(map_root.static_obstacle_rects, map_root.core_spawn_position, map_root.map_half_extent,
			selected_map_id == CircularLaboratoryBuilder.MAP_ID, walkable_regions)

	if core_machine != null and map_data != null:
		core_machine.global_position = map_root.core_spawn_position if map_root != null else Vector3.ZERO
		core_machine.initialize_from_map_data(map_data)

	if building_manager != null:
		building_manager.setup_references(economy_manager, score_manager, nav_validator, structures_container, map_root)

	if wave_director != null and map_root != null:
		var is_expedition: bool = selected_map_id == ExpeditionLaboratory.MAP_ID
		wave_director.expedition_defense = is_expedition
		wave_director.stage_portal_enabled = story_mission_index == 0 and not is_expedition
		wave_director.dynamic_acts_enabled = story_mission_index == 0 and not is_expedition
		wave_director.progression_arsenal_enabled = not is_expedition and story_mission_index == 0 and SaveManager.is_arsenal_progression_enabled()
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

	if expedition != null:
		expedition.start_server()
		return
	spawn_wave_supply_drops()
	_spawn_exploration_salvage()
	spawn_tactical_barrels(false)
	_spawn_story_relays_if_needed()
	if wave_director != null and not wave_director.wave_cleared.is_connected(_on_host_wave_cleared_for_props):
		wave_director.wave_cleared.connect(_on_host_wave_cleared_for_props)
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
	var use_pistol_prog: bool = expedition != null or (wave_director != null and wave_director.progression_arsenal_enabled)
	var primary_idx: int = PlayerSoldier.WEAPON_PISTOL_INDEX if use_pistol_prog else NetworkManager.get_peer_primary_weapon(peer_id)
	player.unlocked_weapon_mask = (1 << primary_idx)
	player.active_weapon_index = primary_idx
	player.setup_identity(peer_id, _color_cursor, p_name)
	_color_cursor += 1
	players_container.add_child(player, true)
	if use_pistol_prog:
		player.set_pistol_start_loadout()
	else:
		player.set_initial_loadout(primary_idx)

	var start_scrap: int = map_data.starting_scrap_per_player if map_data != null else 160
	if roguelike_manager != null:
		roguelike_manager.ensure_player_container(peer_id)
	economy_manager.init_player(peer_id, start_scrap)
	score_manager.register_player(peer_id, p_name, player.color_index)


func _on_peer_unregistered(peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	roguelike_manager.discard_peer_offers(peer_id)
	wave_director.discard_readiness(peer_id)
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


func spawn_floating_text_server(world_pos: Vector3, text_value: String, color: Color, compact: bool = false) -> void:
	if not NetworkManager.is_host():
		return
	_spawn_floating_text_rpc.rpc(world_pos, text_value, color, compact)


func show_enemy_damage_server(peer: int, world_pos: Vector3, amount: float, kind: StringName, critical: bool) -> void:
	if not NetworkManager.is_host() or not _is_peer_reachable(peer):
		return
	var digits: String = str(maxi(1, roundi(amount)))
	var caption: String = "CRÍT %s" % digits if critical else digits
	var tint := Color(1.0, 0.76, 0.30) if critical else Color(0.94, 0.97, 1.0)
	if kind == &"explosion":
		caption = "EXP %s" % digits
		tint = Color(1.0, 0.63, 0.29)
	elif kind == &"mine":
		caption = "MINA %s" % digits
		tint = Color(0.38, 0.97, 0.78)
	_spawn_floating_text_rpc.rpc_id(peer, world_pos, caption, tint, true)


func spawn_wave_supply_drops() -> void:
	if not NetworkManager.is_host() or loot_container == null or map_root == null:
		return
	if map_root.supply_drop_positions.is_empty():
		return
	var supply_count: int = 0
	for child: Node in loot_container.get_children():
		if child is SupplyCrate and not child.exploration_only and not child.is_queued_for_deletion():
			supply_count += 1
	if supply_count >= 3:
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


func _spawn_exploration_salvage() -> void:
	for at: Vector3 in map_root.exploration_salvage_points:
		spawn_supply_crate_server(at, 18, 0.0, true)


func spawn_supply_crate_server(world_pos: Vector3, scrap_amount: int = 30, heal_amount: float = 40.0, exploration_only: bool = false) -> SupplyCrate:
	if not NetworkManager.is_host() or loot_container == null:
		return null
	var scene: PackedScene = LAB_SALVAGE_SCENE if exploration_only else SUPPLY_CRATE_SCENE
	var crate := scene.instantiate() as SupplyCrate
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
	var reward: String = "+%d SUCATAS" % crate.scrap_amount
	if not crate.exploration_only or healed > 0.0:
		reward += " / +%.0f HP" % healed
	spawn_floating_text_server(crate.global_position, reward, Color(1.0, 0.88, 0.25))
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
	apply_boss_strike_server(center_pos, radius, damage)


func apply_boss_strike_server(center_pos: Vector3, radius: float, damage: float) -> void:
	if not NetworkManager.is_host():
		return
	for node: Node in get_tree().get_nodes_in_group(&"players").duplicate():
		var p := node as PlayerSoldier
		if p != null and is_instance_valid(p) and p.life_state == PlayerSoldier.LifeState.ALIVE:
			if absf(p.global_position.y - center_pos.y) <= 0.82 and Vector2(p.global_position.x - center_pos.x, p.global_position.z - center_pos.z).length() <= radius:
				p.apply_damage(damage, 0, &"boss_strike")
	for node: Node in get_tree().get_nodes_in_group(&"structures").duplicate():
		var s := node as DefenseStructure
		if s != null and is_instance_valid(s) and s.health > 0.0:
			if absf(s.global_position.y - center_pos.y) <= 1.4 and Vector2(s.global_position.x - center_pos.x, s.global_position.z - center_pos.z).length() <= radius:
				s.apply_damage(damage * 1.35, 0, &"boss_strike")
	if core_machine != null and core_machine.core_state != CoreMachine.CoreState.DESTROYED:
		if absf(core_machine.global_position.y - center_pos.y) <= 1.4 and Vector2(core_machine.global_position.x - center_pos.x, core_machine.global_position.z - center_pos.z).length() <= radius + 2.0:
			core_machine.apply_damage(damage, 0, &"boss_strike")
	_spawn_explosion_vfx_rpc.rpc(center_pos, radius, Color(1.0, 0.28, 0.14, 0.85), &"enemy_boss")


func on_damage_dealt(attacker_peer_id: int, amount: float, source_type: StringName, is_critical: bool = false) -> void:
	if not NetworkManager.is_host() or attacker_peer_id <= 0:
		return
	score_manager.record_damage(attacker_peer_id, amount, source_type)
	if source_type == &"weapon":
		var tier_up: bool = false
		if is_critical and players_container != null:
			var shooter := players_container.get_node_or_null("Player_%d" % attacker_peer_id) as PlayerSoldier
			if shooter != null:
				tier_up = shooter.register_marksman_action_server(false, true).get("tier_up", false)
		if _is_peer_reachable(attacker_peer_id):
			_notify_hit_marker_rpc.rpc_id(attacker_peer_id, false, is_critical, tier_up)


func on_enemy_killed(
	enemy: EnemyBase,
	killer_peer_id: int,
	contributors: Dictionary,
	source_type: StringName,
	is_critical: bool = false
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
	var tier_up: bool = false
	if source_type == &"weapon" and killer_peer_id > 0 and players_container != null:
		var killer_p := players_container.get_node_or_null("Player_%d" % killer_peer_id) as PlayerSoldier
		if killer_p != null:
			var mk_res: Dictionary = killer_p.register_marksman_action_server(true, is_critical)
			tier_up = mk_res.get("tier_up", false)
			var bonus_scrap: int = int(mk_res.get("bonus_scrap", 0))
			if bonus_scrap > 0:
				economy_manager.award_scrap(killer_peer_id, bonus_scrap, &"marksman_bonus", enemy.global_position)
				spawn_floating_text_server(enemy.global_position + Vector3.UP * 2.1, "+%d PRECISÃO" % bonus_scrap, Color(1.0, 0.84, 0.25))
	field_objectives.notify_enemy_killed(enemy)
	_spawn_enemy_death_vfx_rpc.rpc(enemy.global_position, eid)
	if killer_peer_id > 0 and _is_peer_reachable(killer_peer_id):
		_notify_hit_marker_rpc.rpc_id(killer_peer_id, true, is_critical, tier_up)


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
	if is_ally and source_type in [&"weapon", &"gunner_ballistic"] and players_container != null:
		var shooter := players_container.get_node_or_null("Player_%d" % owner_peer_id) as PlayerSoldier
		if shooter != null:
			var w_idx: int = shooter.active_weapon_index
			if visual_style == &"bullet":
				w_idx = PlayerSoldier.WEAPON_PISTOL_INDEX if shooter.active_weapon_index == PlayerSoldier.WEAPON_PISTOL_INDEX else 0
			elif visual_style == &"plasma":
				w_idx = 1
			elif visual_style == &"grenade":
				w_idx = 2
			elif visual_style == &"sniper":
				w_idx = 3
			shooter.play_synchronized_shot_fx(w_idx, origin, dir)


@rpc("authority", "call_local", "unreliable")
func _spawn_explosion_vfx_rpc(world_pos: Vector3, radius: float, color: Color, enemy_id: StringName = &"") -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	if enemy_id.is_empty():
		AudioManager.play_explosion_at(world_pos, radius)
	else:
		AudioManager.play_enemy_cue(enemy_id, &"strike", world_pos + Vector3.UP * 0.4)
	var vfx := ExplosionVFX.new()
	effects_container.add_child(vfx)
	vfx.setup(world_pos, radius, color, 0.35)


func trigger_spawn_arrival_server(world_pos: Vector3, entry_mode: int, enemy_id: StringName = &"") -> void:
	if not NetworkManager.is_host():
		return
	if entry_mode == SpawnArrivalVFX.EntryMode.TEMPORAL_RIFT:
		_spawn_temporal_rift_rpc.rpc(world_pos)
	else:
		_spawn_enemy_arrival_fx_rpc.rpc(world_pos, entry_mode, String(enemy_id))


@rpc("authority", "call_local", "reliable")
func _spawn_temporal_rift_rpc(world_pos: Vector3) -> void:
	_spawn_enemy_arrival_fx_rpc(world_pos, SpawnArrivalVFX.EntryMode.TEMPORAL_RIFT, "")


@rpc("authority", "call_local", "unreliable")
func _spawn_enemy_arrival_fx_rpc(world_pos: Vector3, entry_mode: int, enemy_id_str: String) -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var vfx := SPAWN_ARRIVAL_VFX_SCRIPT.new() as SpawnArrivalVFX
	effects_container.add_child(vfx)
	vfx.setup(world_pos, entry_mode, StringName(enemy_id_str))
	var lp: PlayerSoldier = get_local_player()
	if lp != null:
		var dist: float = lp.global_position.distance_to(world_pos)
		if entry_mode == SpawnArrivalVFX.EntryMode.BOSS_IMPACT:
			lp.add_camera_trauma(clampf(0.55 - dist * 0.008, 0.18, 0.55))
		elif entry_mode == SpawnArrivalVFX.EntryMode.DROP_POD and dist < 24.0:
			lp.add_camera_trauma(clampf(0.22 * (1.0 - dist / 24.0), 0.05, 0.22))


func _on_host_wave_cleared_for_props(wave_index: int) -> void:
	if not NetworkManager.is_host():
		return
	if wave_index == 3 or wave_index == 7:
		spawn_tactical_barrels(true)


func spawn_tactical_barrels(replenish_only: bool = false) -> void:
	if not NetworkManager.is_host() or props_container == null or map_root == null:
		return
	if not replenish_only:
		for child: Node in props_container.get_children():
			child.queue_free()
	for b_pos: Vector3 in map_root.explosive_barrel_spawn_points:
		if replenish_only:
			var already_there: bool = false
			for child: Node in props_container.get_children():
				var eb := child as ExplosiveBarrel
				if eb != null and is_instance_valid(eb) and not eb.is_detonated and eb.global_position.distance_to(b_pos) < 0.9:
					already_there = true
					break
			if already_there:
				continue
		var barrel := EXPLOSIVE_BARREL_SCENE.instantiate() as ExplosiveBarrel
		barrel.name = "ExplosiveBarrel_%d" % _next_barrel_uid
		_next_barrel_uid += 1
		barrel.position = b_pos
		props_container.add_child(barrel, true)


func trigger_barrel_explosion_fx_server(origin: Vector3, ground_pos: Vector3, radius: float) -> void:
	if not NetworkManager.is_host():
		return
	_spawn_explosion_vfx_rpc.rpc(origin, radius, Color(1.0, 0.42, 0.10, 0.92), &"")
	_spawn_scorch_mark_rpc.rpc(ground_pos, radius * 0.44)


@rpc("authority", "call_local", "unreliable")
func _spawn_scorch_mark_rpc(ground_pos: Vector3, scorch_radius: float) -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var mark := MeshInstance3D.new()
	mark.name = "BarrelScorchMark"
	var q := QuadMesh.new()
	q.size = Vector2(scorch_radius * 2.0, scorch_radius * 2.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	grad.colors = PackedColorArray([
		Color(0.03, 0.025, 0.02, 0.86),
		Color(0.06, 0.045, 0.035, 0.65),
		Color(0.10, 0.07, 0.05, 0.25),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.96
	mat.metallic = 0.0
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	q.material = mat
	mark.mesh = q
	mark.position = Vector3(ground_pos.x, ground_pos.y + 0.04, ground_pos.z)
	mark.rotation_degrees.x = -90.0
	effects_container.add_child(mark)
	var tw := mark.create_tween()
	tw.tween_interval(18.0)
	tw.tween_property(mat, "albedo_color:a", 0.0, 4.0)
	tw.tween_callback(mark.queue_free)


@rpc("authority", "call_local", "unreliable")
func _spawn_enemy_death_vfx_rpc(world_pos: Vector3, enemy_id: StringName) -> void:
	if enemy_id == &"enemy_boss":
		EventBus.boss_defeated.emit(enemy_id)
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var death_vfx := EnemyDeathVFX.new()
	effects_container.add_child(death_vfx)
	death_vfx.setup(world_pos, enemy_id, get_local_player())


@rpc("authority", "call_local", "unreliable")
func _spawn_telegraph_vfx_rpc(
	world_pos: Vector3, radius: float, telegraph_time: float, tint: Color = Color(1.0, 0.28, 0.16),
	enemy_id: StringName = &"", audio_source: Vector3 = Vector3.INF
) -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	AudioManager.play_enemy_cue(enemy_id, &"warn", audio_source if audio_source.is_finite() else world_pos)
	var tele := TELEGRAPH_VFX_SCRIPT.new() as TelegraphZoneVFX
	effects_container.add_child(tele)
	tele.setup(world_pos, radius, telegraph_time, tint, enemy_id == &"enemy_leaper")


@rpc("authority", "call_local", "unreliable")
func _notify_hit_marker_rpc(is_kill: bool, is_critical: bool, tier_up: bool) -> void:
	EventBus.local_hit_confirmed.emit(is_kill, is_critical)
	if tier_up:
		AudioManager.play_cinematic_cue(&"marksman_tier_up")
	else:
		AudioManager.play_sfx(&"critical_marker" if is_critical else &"hit_marker", 0.03)


@rpc("authority", "call_local", "unreliable")
func _notify_pickup_sfx_rpc() -> void:
	AudioManager.play_sfx(&"pickup_scrap", 0.04)


@rpc("authority", "call_local", "unreliable")
func _spawn_floating_text_rpc(world_pos: Vector3, text_value: String, color: Color, compact: bool) -> void:
	if effects_container == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	var label := FLOATING_TEXT_SCRIPT.new() as FloatingText3D
	effects_container.add_child(label)
	label.setup(world_pos, text_value, color, compact)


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
	field_objectives.cancel_for_transition()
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
	var portal_pos: Vector3 = _stage_portal_position()
	var next_name: String = str(MAP_DISPLAY_NAMES.get(next_id, "Próximo Setor"))
	_spawn_stage_portal_rpc.rpc(portal_pos, String(next_id), next_name)
	return _active_portal


func _on_stage_portal_requested(_completed_stage_idx: int, is_mid_stage: bool) -> void:
	if not NetworkManager.is_host() or _is_transitioning_stage:
		return
	var next_id: StringName = _get_next_circuit_map_id()
	_pending_portal_next_map = next_id
	_pending_portal_mid_stage = is_mid_stage
	var portal_pos: Vector3 = _stage_portal_position()
	var next_name: String = str(MAP_DISPLAY_NAMES.get(next_id, "Próximo Setor"))
	_spawn_stage_portal_rpc.rpc(portal_pos, String(next_id), next_name)


func _stage_portal_position() -> Vector3:
	return BunkerWoods.PORTAL_POSITION if selected_map_id == BunkerWoods.MAP_ID else Vector3(0, 0, 7.2)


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
	field_objectives.cancel_for_transition()
	var next_stage_num: int = wave_director.current_stage_index + 1 if wave_director != null else 2
	var next_name: String = str(MAP_DISPLAY_NAMES.get(next_map_id, "Novo Setor"))
	_play_stage_warp_rpc.rpc(String(next_map_id), next_name, next_stage_num)

	var delay_s: float = 0.05 if DisplayServer.get_name().to_lower().contains("headless") else 1.25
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
			p.reset_physics_interpolation()

	if core_machine != null and map_data != null:
		core_machine.initialize_from_map_data(map_data)
		if roguelike_manager != null:
			core_machine.refresh_team_modifiers(roguelike_manager)

	if wave_director != null and map_root != null and map_data != null:
		var is_large: bool = (next_map_id == &"canyon_depot")
		wave_director.resume_after_stage_portal(map_data.waves, map_root.enemy_spawn_points, is_mid_stage, next_stage_num, is_large)
	spawn_wave_supply_drops()
	_spawn_exploration_salvage()
	spawn_tactical_barrels(false)
	_is_transitioning_stage = false


func _clear_dynamic_entities_for_stage_swap() -> void:
	for container: Node in [enemies_container, projectiles_container, loot_container, props_container]:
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
	EventBus.stage_transition_started.emit(StringName(next_map_id_str), next_map_name, stage_num)


@rpc("authority", "call_local", "reliable")
func _apply_biome_swap_rpc(next_map_id_str: String, _stage_num: int) -> void:
	var next_id := StringName(next_map_id_str)
	selected_map_id = next_id
	if hud_ui != null:
		hud_ui.refresh_map_legend()
	AudioManager.set_active_biome_music(next_id)
	if MAP_DATA_PATHS.has(next_id):
		var loaded_map := load(str(MAP_DATA_PATHS[next_id])) as MapData
		if loaded_map != null:
			map_data = loaded_map.duplicate() as MapData
	if _active_portal != null and is_instance_valid(_active_portal):
		_active_portal.queue_free()
		_active_portal = null
	if map_root != null:
		map_root.apply_layout_variant(next_id)
		if core_machine != null:
			core_machine.global_position = map_root.core_spawn_position
			core_machine.reset_physics_interpolation()
		sync_interior_roof_for_local_camera()
		if nav_validator != null:
			nav_validator.initialize(map_root.static_obstacle_rects, map_root.core_spawn_position, map_root.map_half_extent,
				selected_map_id == CircularLaboratoryBuilder.MAP_ID)
	if not NetworkManager.is_host() and projectiles_container != null:
		for child: Node in projectiles_container.get_children():
			child.queue_free()


func sync_interior_roof_for_local_camera() -> void:
	if map_root == null:
		return
	var lp: PlayerSoldier = get_local_player()
	var show_roof: bool = (lp != null and lp.is_fps_mode())
	map_root.set_interior_roof_visible(show_roof)


func request_unlock_weapon(weapon_idx: int) -> void:
	var idx: int = clampi(weapon_idx, 0, 3)
	if NetworkManager.is_host():
		request_unlock_weapon_rpc(idx)
	else:
		request_unlock_weapon_rpc.rpc_id(1, idx)


@rpc("any_peer", "call_local", "reliable")
func request_unlock_weapon_rpc(weapon_idx: int) -> void:
	if not NetworkManager.is_host() or players_container == null or economy_manager == null:
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		sender_id = NetworkManager.get_local_peer_id()
	var p := players_container.get_node_or_null("Player_%d" % sender_id) as PlayerSoldier
	if p == null or p.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
		return
	var idx: int = clampi(weapon_idx, 0, p.weapon_arsenal.size() - 1)
	if p.is_weapon_unlocked(idx):
		return
	if p.get_unlocked_weapon_count() >= PlayerSoldier.MAX_EQUIPPED_WEAPONS:
		_dispatch_loadout_feedback(sender_id, false, "ARSENAL CHEIO (2/2 ARMAS)", -1)
		return
	if not economy_manager.try_spend(sender_id, PlayerSoldier.SECONDARY_WEAPON_COST, &"weapon_unlock"):
		_dispatch_loadout_feedback(sender_id, false, "2ª ARMA CUSTA %d SUCATAS" % PlayerSoldier.SECONDARY_WEAPON_COST, -1)
		return
	if p.unlock_weapon_server(idx):
		var w_data: WeaponData = p.weapon_arsenal[idx]
		var w_name: String = w_data.display_name.to_upper() if w_data != null else ("ARMA %d" % (idx + 1))
		_dispatch_loadout_feedback(sender_id, true, "2ª ARMA DESBLOQUEADA: %s" % w_name, idx)


func _dispatch_loadout_feedback(target_peer_id: int, success: bool, msg: String, unlocked_idx: int) -> void:
	if NetworkManager.is_network_session_active and target_peer_id != 1:
		_notify_loadout_feedback_rpc.rpc_id(target_peer_id, target_peer_id, success, msg, unlocked_idx)
	else:
		_notify_loadout_feedback_rpc(target_peer_id, success, msg, unlocked_idx)


@rpc("authority", "call_local", "reliable")
func _notify_loadout_feedback_rpc(target_peer_id: int, success: bool, msg: String, unlocked_idx: int) -> void:
	if target_peer_id != NetworkManager.get_local_peer_id():
		return
	if success and unlocked_idx >= 0:
		var lp: PlayerSoldier = get_local_player()
		if lp != null and lp.input_state != null:
			lp.input_state.selected_weapon_index = unlocked_idx
	EventBus.loadout_feedback.emit(target_peer_id, success, msg)
