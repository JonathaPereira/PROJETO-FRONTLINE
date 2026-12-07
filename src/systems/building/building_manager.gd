class_name BuildingManager
extends Node
## Gerencia pré-visualização local e validação autoritativa de 4 estruturas (DEC-008, DEC-011).

signal build_mode_changed(active: bool, structure_data: StructureData)
signal build_feedback(success: bool, reason: StringName)

const CORE_LINK_RADIUS: float = 28.0
const BASTION_RADIUS: float = 5.5
var _network_delay: float = 0.0

const TURRET_PAD_SNAP_RADIUS: float = 2.6
const BASE_MAX_TURRETS_PER_PLAYER: int = 4
const MAX_TURRETS_PER_PLAYER_CAP: int = 10
const MAX_BARRIERS_PER_PLAYER: int = 5

@export var structure_catalog: Array[StructureData] = [
	preload("res://src/data/resources/structures/auto_turret.tres"),
	preload("res://src/data/resources/structures/cannon_turret.tres"),
	preload("res://src/data/resources/structures/freeze_turret.tres"),
	preload("res://src/data/resources/structures/defense_barrier.tres"),
]

var selected_slot_index: int = 0
var is_build_mode: bool = false
var _next_structure_uid: int = 1
var _preview_root: Node3D = null
var _preview_box: MeshInstance3D = null
var _preview_ring: MeshInstance3D = null
var _preview_mat: StandardMaterial3D = null
var _preview_pos: Vector3 = Vector3.ZERO
var _preview_valid: bool = false
var _y_hold_time: float = 0.0
var _b_hold_time: float = 0.0
var _b_hold_triggered: bool = false
var _v_hold_time: float = 0.0
var _v_hold_triggered: bool = false
var _x_hold_time: float = 0.0
var _x_hold_triggered: bool = false

var _economy_manager: EconomyManager = null
var _score_manager: ScoreManager = null
var _nav_validator: NavigationValidator = null
var _structures_container: Node3D = null
var _map_node: OutpostAlphaMap = null


func setup_references(
	economy: EconomyManager,
	score: ScoreManager,
	validator: NavigationValidator,
	structures_container: Node3D,
	map_node: OutpostAlphaMap
) -> void:
	_economy_manager = economy
	_score_manager = score
	_nav_validator = validator
	_structures_container = structures_container
	_map_node = map_node


func _ready() -> void:
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_create_preview_visual()


func get_selected_structure_data() -> StructureData:
	if structure_catalog.is_empty():
		return null
	return structure_catalog[clampi(selected_slot_index, 0, structure_catalog.size() - 1)]


func get_max_turrets_for_current_wave(wave_override: int = -1) -> int:
	var wave_idx: int = wave_override
	var stage_idx: int = 1
	var tree: SceneTree = get_tree()
	var mw: Node = tree.get_first_node_in_group(&"match_world") if tree != null else null
	if mw != null and mw.get("wave_director") != null:
		stage_idx = maxi(1, int(mw.wave_director.current_stage_index))
		if wave_idx <= 0:
			wave_idx = maxi(1, int(mw.wave_director.current_wave_index))
	if wave_idx <= 0:
		wave_idx = 1

	var base_cap: int = BASE_MAX_TURRETS_PER_PLAYER
	if wave_idx >= 9:
		base_cap = 10
	elif wave_idx >= 7:
		base_cap = 9
	elif wave_idx >= 5:
		base_cap = 8
	elif wave_idx == 4:
		base_cap = 7
	elif wave_idx == 3:
		base_cap = 6
	elif wave_idx == 2:
		base_cap = 5
	var stage_bonus: int = 1 if (stage_idx >= 2 and wave_override <= 0) else 0
	return clampi(base_cap + stage_bonus, BASE_MAX_TURRETS_PER_PLAYER, MAX_TURRETS_PER_PLAYER_CAP)


func get_next_slot_unlock_wave(wave_override: int = -1) -> int:
	var wave_idx: int = wave_override
	if wave_idx <= 0:
		var tree: SceneTree = get_tree()
		var mw := tree.get_first_node_in_group(&"match_world") if tree != null else null
		wave_idx = maxi(1, int(mw.wave_director.current_wave_index)) if (mw != null and mw.get("wave_director") != null) else 1
	var cur_cap: int = get_max_turrets_for_current_wave(wave_idx)
	if cur_cap >= MAX_TURRETS_PER_PLAYER_CAP:
		return 0
	for nxt: int in range(wave_idx + 1, 15):
		if get_max_turrets_for_current_wave(nxt) > cur_cap:
			return nxt
	return 0


func get_player_structure_counts(peer_id: int) -> Dictionary:
	var turrets_n: int = 0
	var barriers_n: int = 0
	if _structures_container != null:
		for child: Node in _structures_container.get_children():
			var ds := child as DefenseStructure
			if ds == null or ds.health <= 0.0 or ds.owner_peer_id != peer_id:
				continue
			if ds.structure_data != null and ds.structure_data.id == &"defense_barrier":
				barriers_n += 1
			else:
				turrets_n += 1
	return {
		"turrets": turrets_n,
		"barriers": barriers_n,
		"max_turrets": get_max_turrets_for_current_wave(),
		"max_barriers": MAX_BARRIERS_PER_PLAYER,
	}


func get_effective_build_cost(peer_id: int, s_data: StructureData) -> int:
	if s_data == null:
		return 0
	var counts: Dictionary = get_player_structure_counts(peer_id)
	var category: String = "barriers" if s_data.id == &"defense_barrier" else "turrets"
	return roundi(float(s_data.scrap_cost) * (1.0 + s_data.additional_build_markup * int(counts[category])))



func refund_and_clear_all_structures_for_stage_transition(bonus_per_player: int = 120) -> Dictionary:
	if not NetworkManager.is_host():
		return {}
	var refunded_by_peer: Dictionary = {}
	if _structures_container != null:
		for child: Node in _structures_container.get_children().duplicate():
			var ds := child as DefenseStructure
			if ds != null:
				if ds.operator_peer_id > 0:
					dismount_player_server(ds.operator_peer_id)
				var pid: int = ds.owner_peer_id
				var invested: int = ds.total_scrap_invested
				if invested <= 0 and ds.structure_data != null:
					invested = ds.structure_data.scrap_cost
				refunded_by_peer[pid] = int(refunded_by_peer.get(pid, 0)) + invested
				if _nav_validator != null:
					_nav_validator.unregister_structure(ds.structure_uid)
				ds.queue_free()
			else:
				child.queue_free()

	if _economy_manager != null:
		for pid_var: Variant in _economy_manager.wallets.keys():
			var pid: int = int(pid_var)
			var total_ref: int = int(refunded_by_peer.get(pid, 0)) + bonus_per_player
			if total_ref > 0:
				_economy_manager.award_scrap(pid, total_ref, &"stage_portal_rebuild")
				refunded_by_peer[pid] = total_ref
	return refunded_by_peer


func has_bastion_at(point: Vector3) -> bool:
	if _structures_container == null:
		return false
	for child: Node in _structures_container.get_children():
		if child is DefenseBarrier and child.health > 0.0 and not child.is_queued_for_deletion():
			if point.distance_squared_to(child.global_position) <= BASTION_RADIUS * BASTION_RADIUS:
				return true
	return false


func _refresh_defense_network() -> void:
	if _structures_container == null:
		return
	var world := _structures_container.get_parent() as MatchWorld
	if world == null or world.core_machine == null:
		return
	var core: CoreMachine = world.core_machine
	for child: Node in _structures_container.get_children():
		var tower := child as DefenseStructure
		if tower == null or tower is DefenseBarrier:
			continue
		tower.core_linked = core.hull > 0.0 and tower.global_position.distance_squared_to(core.global_position) <= CORE_LINK_RADIUS * CORE_LINK_RADIUS
		tower.bastion_linked = has_bastion_at(tower.global_position)


func _process(delta: float) -> void:
	if NetworkManager.is_host():
		_network_delay -= delta
		if _network_delay <= 0.0:
			_network_delay = 0.25
			_refresh_defense_network()
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if InputDeviceManager.is_gameplay_input_blocked():
		if is_build_mode:
			set_build_mode(false)
		return
	var local_player: PlayerSoldier = _get_local_player()
	if local_player == null or local_player.life_state != PlayerSoldier.LifeState.ALIVE or local_player.mounted_turret_uid > 0:
		if is_build_mode:
			set_build_mode(false)
		if local_player != null and local_player.mounted_turret_uid > 0:
			_process_structure_management_input(local_player)
		return

	var pad_zoom_combo_held: bool = InputDeviceManager.is_using_gamepad() and Input.is_action_pressed("scoreboard")
	var sniper_zoom_combo_held: bool = InputDeviceManager.is_using_gamepad() and local_player.is_sniper_ads_active()
	if not pad_zoom_combo_held and not sniper_zoom_combo_held:
		if Input.is_action_just_pressed("structure_slot_1"):
			_select_or_toggle_slot(0)
			return
		if Input.is_action_just_pressed("structure_slot_2"):
			_select_or_toggle_slot(1)
			return
		if Input.is_action_just_pressed("structure_slot_3"):
			_select_or_toggle_slot(2)
			return
		if Input.is_action_just_pressed("structure_slot_4"):
			_select_or_toggle_slot(3)
			return
	if Input.is_action_just_pressed("build_mode"):
		set_build_mode(not is_build_mode)
		return

	if not is_build_mode:
		_process_structure_management_input(local_player)
		return

	if Input.is_action_just_pressed("build_cancel"):
		set_build_mode(false)
		return

	_update_preview_transform(local_player)

	var active_data: StructureData = get_selected_structure_data()
	if active_data != null and Input.is_action_just_pressed("build_confirm"):
		if _preview_valid:
			request_build_structure.rpc_id(1, active_data.id, _preview_pos)
			set_build_mode(false)
		else:
			build_feedback.emit(false, &"invalid_position")


func _select_or_toggle_slot(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= structure_catalog.size():
		return
	if is_build_mode and selected_slot_index == slot_idx:
		set_build_mode(false)
		return
	selected_slot_index = slot_idx
	set_build_mode(true)


func set_build_mode(active: bool) -> void:
	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if active and world != null and world.expedition != null and not world.expedition.can_build():
		build_feedback.emit(false, &"expedition_core_offline")
		return
	is_build_mode = active
	var local_player: PlayerSoldier = _get_local_player()
	if local_player != null:
		local_player.is_build_mode_active = active
		if not active:
			local_player.arm_post_build_fire_lock(0.18)
	_refresh_preview_dimensions()
	if _preview_root != null:
		_preview_root.visible = active
	build_mode_changed.emit(active, get_selected_structure_data())


@rpc("any_peer", "call_local", "reliable")
func request_build_structure(structure_id: StringName, world_pos: Vector3) -> void:
	if not NetworkManager.is_host():
		return

	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1

	var result: Dictionary = try_build_structure_server(sender_id, structure_id, world_pos)
	var ok: bool = bool(result.get("success", false))
	var reason: StringName = result.get("reason", &"")
	_notify_build_result_rpc.rpc_id(sender_id, ok, reason)


func snap_build_position(world_pos: Vector3) -> Dictionary:
	if _map_node != null and not _map_node.turret_pad_positions.is_empty():
		var best_pad := Vector3.ZERO
		var best_dist: float = TURRET_PAD_SNAP_RADIUS
		var found_pad: bool = false
		for pad_pos: Vector3 in _map_node.turret_pad_positions:
			var d: float = Vector2(world_pos.x - pad_pos.x, world_pos.z - pad_pos.z).length()
			if d <= best_dist:
				best_dist = d
				best_pad = pad_pos
				found_pad = true
		if found_pad:
			return {"pos": best_pad, "snapped_to_pad": true}

	var floor_y: float = maxf(0.0, world_pos.y)
	if _map_node != null and _map_node.is_inside_tree():
		var w3d := _map_node.get_world_3d()
		if w3d != null and w3d.direct_space_state != null:
			var from_p := Vector3(snappedf(world_pos.x, 1.0), world_pos.y + 4.0, snappedf(world_pos.z, 1.0))
			var to_p := Vector3(from_p.x, -2.0, from_p.z)
			var q := PhysicsRayQueryParameters3D.create(from_p, to_p, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			var hit: Dictionary = w3d.direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				floor_y = maxf(0.0, (hit["position"] as Vector3).y)

	return {
		"pos": Vector3(snappedf(world_pos.x, 1.0), floor_y, snappedf(world_pos.z, 1.0)),
		"snapped_to_pad": false,
	}


func try_build_structure_server(owner_peer_id: int, structure_id: StringName, world_pos: Vector3) -> Dictionary:
	if not NetworkManager.is_host():
		return {"success": false, "reason": &"not_host"}
	var s_data: StructureData = _find_structure_data(structure_id)
	if s_data == null:
		return {"success": false, "reason": &"unknown_structure"}
	if _economy_manager == null or _nav_validator == null or _structures_container == null or _map_node == null:
		return {"success": false, "reason": &"missing_systems"}

	var world := get_tree().get_first_node_in_group(&"match_world") as MatchWorld
	if world != null and world.expedition != null and not world.expedition.can_build():
		return {"success": false, "reason": &"expedition_core_offline"}

	if _map_node.layout_variant == BunkerWoods.MAP_ID and not BunkerWoods.can_build_at(world_pos):
		return {"success": false, "reason": &"woods_build_area"}
	var snap_res: Dictionary = snap_build_position(world_pos)
	var snapped_pos: Vector3 = snap_res["pos"]
	if world != null and world.expedition != null and not ExpeditionLaboratory.is_defense_position(snapped_pos):
		return {"success": false, "reason": &"expedition_build_area"}

	if _map_node.layout_variant == BunkerWoods.MAP_ID and not BunkerWoods.can_build_at(snapped_pos):
		return {"success": false, "reason": &"woods_build_area"}

	var nav_check: Dictionary = _nav_validator.can_place_structure(
		snapped_pos,
		s_data.footprint_size,
		_map_node.core_spawn_position,
		_map_node.enemy_spawn_points
	)
	if not bool(nav_check.get("valid", false)):
		return {"success": false, "reason": nav_check.get("reason", &"invalid_placement")}

	var counts: Dictionary = get_player_structure_counts(owner_peer_id)
	if s_data.id == &"defense_barrier":
		if int(counts["barriers"]) >= int(counts["max_barriers"]):
			return {"success": false, "reason": &"barrier_limit_reached"}
	else:
		if int(counts["turrets"]) >= int(counts["max_turrets"]):
			return {"success": false, "reason": &"turret_limit_reached"}

	var eff_cost: int = get_effective_build_cost(owner_peer_id, s_data)
	if not _economy_manager.can_afford(owner_peer_id, eff_cost):
		return {"success": false, "reason": &"insufficient_scrap"}

	var packed := load(s_data.scene_path) as PackedScene
	if packed == null:
		return {"success": false, "reason": &"scene_load_failed"}
	if not _economy_manager.try_spend(owner_peer_id, eff_cost, &"build_%s" % s_data.id):
		return {"success": false, "reason": &"insufficient_scrap"}

	var structure := packed.instantiate() as DefenseStructure
	var uid: int = _next_structure_uid
	_next_structure_uid += 1
	structure.name = "Structure_%d" % uid
	structure.structure_data = s_data
	structure.total_scrap_invested = eff_cost
	structure.setup_owner(uid, owner_peer_id)
	structure.position = snapped_pos
	_structures_container.add_child(structure, true)

	_nav_validator.register_structure(uid, snapped_pos, s_data.footprint_size)
	_map_node.rebake_navigation_async()

	if _score_manager != null:
		_score_manager.record_structure_built(owner_peer_id)

	_broadcast_structure_event_rpc.rpc(&"built", snapped_pos, owner_peer_id)
	return {"success": true, "reason": &"", "structure_uid": uid}


@rpc("any_peer", "call_local", "reliable")
func request_upgrade_nearest_structure() -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	var res: Dictionary = try_upgrade_nearest_structure_server(sender_id)
	_notify_build_result_rpc.rpc_id(sender_id, bool(res.get("success", false)), res.get("reason", &""))


func try_upgrade_nearest_structure_server(peer_id: int) -> Dictionary:
	if not NetworkManager.is_host() or _economy_manager == null or _structures_container == null:
		return {"success": false, "reason": &"missing_systems"}
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world == null:
		return {"success": false, "reason": &"missing_world"}
	var player := match_world.get_node_or_null("PlayersContainer/Player_%d" % peer_id) as PlayerSoldier
	if player == null or player.life_state != PlayerSoldier.LifeState.ALIVE:
		return {"success": false, "reason": &"player_unavailable"}
	var target_s: DefenseStructure = player.find_nearest_upgradeable_structure(5.2)
	if target_s == null:
		return {"success": false, "reason": &"no_upgradeable_structure"}
	return try_upgrade_structure_server(peer_id, target_s)


func try_upgrade_structure_by_uid_server(peer_id: int, structure_uid: int) -> Dictionary:
	if not NetworkManager.is_host() or _structures_container == null:
		return {"success": false, "reason": &"missing_systems"}
	for child: Node in _structures_container.get_children():
		var s := child as DefenseStructure
		if s != null and s.structure_uid == structure_uid:
			return try_upgrade_structure_server(peer_id, s)
	return {"success": false, "reason": &"structure_not_found"}


func try_upgrade_structure_server(peer_id: int, structure: DefenseStructure) -> Dictionary:
	if not NetworkManager.is_host():
		return {"success": false, "reason": &"not_host"}
	if not is_instance_valid(structure) or structure.is_queued_for_deletion() or structure.health <= 0.0:
		return {"success": false, "reason": &"structure_not_found"}
	if not structure.can_upgrade():
		return {"success": false, "reason": &"max_level"}
	var cost: int = structure.get_upgrade_cost()
	if not _economy_manager.can_afford(peer_id, cost):
		return {"success": false, "reason": &"insufficient_scrap"}
	if not _economy_manager.try_spend(peer_id, cost, &"upgrade_%s" % (structure.structure_data.id if structure.structure_data != null else &"turret")):
		return {"success": false, "reason": &"insufficient_scrap"}
	if not structure.apply_upgrade():
		return {"success": false, "reason": &"upgrade_failed"}
	structure.total_scrap_invested += cost
	if _score_manager != null:
		_score_manager.record_repair(peer_id, 65.0, false)
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	if match_world != null and match_world.has_method("spawn_floating_text_server"):
		match_world.call("spawn_floating_text_server", structure.global_position, "UPGRADE NV.%d!" % structure.upgrade_level, Color(1.0, 0.85, 0.25))
	_broadcast_structure_event_rpc.rpc(&"upgraded", structure.global_position, peer_id)
	return {"success": true, "reason": &"", "upgrade_level": structure.upgrade_level}


func _process_structure_management_input(local_player: PlayerSoldier) -> void:
	var dt: float = get_process_delta_time()
	var using_pad: bool = InputDeviceManager.is_using_gamepad()
	if using_pad and Input.is_action_pressed("scoreboard"):
		_y_hold_time = 0.0
		return

	if local_player.mounted_turret_uid > 0:
		if using_pad:
			if (
				Input.is_action_just_pressed("reload")
				or Input.is_action_just_pressed("upgrade_structure")
				or Input.is_action_just_pressed("jump")
			):
				request_toggle_manual_turret.rpc_id(1)
		else:
			if (
				Input.is_action_just_pressed("toggle_manual_turret")
				or Input.is_action_just_pressed("dash")
				or Input.is_action_just_pressed("build_cancel")
			):
				request_toggle_manual_turret.rpc_id(1)
		_x_hold_time = 0.0
		_x_hold_triggered = false
		_b_hold_time = 0.0
		_b_hold_triggered = false
		_v_hold_time = 0.0
		_v_hold_triggered = false
		return

	if Input.is_action_just_pressed("cycle_turret_priority"):
		request_cycle_turret_priority.rpc_id(1)

	if using_pad:
		if Input.is_action_just_pressed("toggle_manual_turret"):
			request_toggle_manual_turret.rpc_id(1)
		if Input.is_action_just_pressed("dismantle_structure"):
			request_dismantle_nearest_structure.rpc_id(1)
		# Segurar [X] (0.35s) perto de uma torreta assume controle manual direto
		if Input.is_action_pressed("reload") and local_player.find_nearest_controllable_turret(5.2) != null:
			_x_hold_time += dt
			if _x_hold_time >= 0.35 and not _x_hold_triggered:
				_x_hold_triggered = true
				request_toggle_manual_turret.rpc_id(1)
		else:
			_x_hold_time = 0.0
			_x_hold_triggered = false

		# No controle Xbox: toque curto em [B] evolui; segurar [B] (0.7s) desmonta a estrutura
		if Input.is_action_pressed("upgrade_structure"):
			_b_hold_time += dt
			if _b_hold_time >= 0.70 and not _b_hold_triggered:
				_b_hold_triggered = true
				request_dismantle_nearest_structure.rpc_id(1)
		elif Input.is_action_just_released("upgrade_structure"):
			if not _b_hold_triggered and _b_hold_time < 0.55:
				request_upgrade_nearest_structure.rpc_id(1)
			_b_hold_time = 0.0
			_b_hold_triggered = false
		else:
			_b_hold_time = 0.0
			_b_hold_triggered = false

		if Input.is_action_pressed("interact"):
			_y_hold_time += dt
		elif Input.is_action_just_released("interact"):
			var near_s := local_player.find_nearest_turret_for_priority(5.0)
			if _y_hold_time > 0.0 and _y_hold_time < PlayerSoldier.PAD_INTERACT_HOLD and near_s != null and not near_s.needs_repair():
				request_cycle_turret_priority.rpc_id(1)
			_y_hold_time = 0.0
		else:
			_y_hold_time = 0.0
	else:
		if Input.is_action_just_pressed("toggle_manual_turret"):
			request_toggle_manual_turret.rpc_id(1)
		if Input.is_action_just_pressed("upgrade_structure"):
			request_upgrade_nearest_structure.rpc_id(1)
		if Input.is_action_pressed("dismantle_structure"):
			_v_hold_time += dt
			if _v_hold_time >= 0.65 and not _v_hold_triggered:
				_v_hold_triggered = true
				request_dismantle_nearest_structure.rpc_id(1)
		else:
			_v_hold_time = 0.0
			_v_hold_triggered = false


@rpc("any_peer", "call_local", "reliable")
func request_toggle_manual_turret() -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	var res: Dictionary = try_toggle_manual_turret_server(sender_id)
	_notify_build_result_rpc.rpc_id(sender_id, bool(res.get("success", false)), res.get("reason", &""))


func try_toggle_manual_turret_server(peer_id: int) -> Dictionary:
	if not NetworkManager.is_host() or _structures_container == null:
		return {"success": false, "reason": &"missing_systems"}
	var mw := get_tree().get_first_node_in_group(&"match_world")
	if mw == null:
		return {"success": false, "reason": &"missing_world"}
	var player := mw.get_node_or_null("PlayersContainer/Player_%d" % peer_id) as PlayerSoldier
	if player == null or player.life_state != PlayerSoldier.LifeState.ALIVE:
		return {"success": false, "reason": &"player_unavailable"}
	if player.mounted_turret_uid > 0:
		dismount_player_server(peer_id)
		return {"success": true, "reason": &"", "mounted": false}
	var turret: DefenseStructure = player.find_nearest_controllable_turret(5.2)
	if turret == null:
		return {"success": false, "reason": &"no_controllable_turret"}
	return try_mount_turret_by_uid_server(peer_id, turret.structure_uid)


func try_mount_turret_by_uid_server(peer_id: int, structure_uid: int) -> Dictionary:
	if not NetworkManager.is_host() or _structures_container == null:
		return {"success": false, "reason": &"missing_systems"}
	var mw := get_tree().get_first_node_in_group(&"match_world")
	if mw == null:
		return {"success": false, "reason": &"missing_world"}
	var player := mw.get_node_or_null("PlayersContainer/Player_%d" % peer_id) as PlayerSoldier
	if player == null or player.life_state != PlayerSoldier.LifeState.ALIVE:
		return {"success": false, "reason": &"player_unavailable"}
	var turret: DefenseStructure = null
	for child: Node in _structures_container.get_children():
		var ds := child as DefenseStructure
		if ds != null and ds.structure_uid == structure_uid:
			turret = ds
			break
	if turret == null or not turret.supports_manual_control():
		return {"success": false, "reason": &"no_controllable_turret"}
	if turret.operator_peer_id > 0 and turret.operator_peer_id != peer_id:
		return {"success": false, "reason": &"turret_occupied"}
	if player.mounted_turret_uid > 0 and player.mounted_turret_uid != structure_uid:
		dismount_player_server(peer_id)
	turret.set_operator_server(peer_id)
	player.mounted_turret_uid = structure_uid
	player.is_build_mode_active = false
	if mw.has_method("spawn_floating_text_server"):
		mw.call("spawn_floating_text_server", turret.global_position + Vector3(0.0, 2.0, 0.0), "CONTROLE MANUAL!", Color(1.0, 0.85, 0.22))
	return {"success": true, "reason": &"", "mounted": true, "structure_uid": structure_uid}


func dismount_player_server(peer_id: int) -> bool:
	if not NetworkManager.is_host():
		return false
	var tree: SceneTree = get_tree()
	var mw := tree.get_first_node_in_group(&"match_world") if tree != null else null
	if mw != null:
		var player := mw.get_node_or_null("PlayersContainer/Player_%d" % peer_id) as PlayerSoldier
		if player != null:
			player.mounted_turret_uid = 0
	if _structures_container != null:
		for child: Node in _structures_container.get_children():
			var ds := child as DefenseStructure
			if ds != null and ds.operator_peer_id == peer_id:
				ds.set_operator_server(0)
	return true


@rpc("any_peer", "call_local", "reliable")
func request_cycle_turret_priority() -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	var res: Dictionary = try_cycle_nearest_turret_priority_server(sender_id)
	_notify_build_result_rpc.rpc_id(sender_id, bool(res.get("success", false)), res.get("reason", &""))


func try_cycle_nearest_turret_priority_server(peer_id: int) -> Dictionary:
	if not NetworkManager.is_host() or _structures_container == null:
		return {"success": false, "reason": &"missing_systems"}
	var mw := get_tree().get_first_node_in_group(&"match_world")
	if mw == null:
		return {"success": false, "reason": &"missing_world"}
	var player := mw.get_node_or_null("PlayersContainer/Player_%d" % peer_id) as PlayerSoldier
	if player == null or player.life_state != PlayerSoldier.LifeState.ALIVE:
		return {"success": false, "reason": &"player_unavailable"}
	var turret: DefenseStructure = player.find_nearest_turret_for_priority(5.2)
	if turret == null:
		return {"success": false, "reason": &"no_turret_nearby"}
	turret.cycle_target_priority()
	if mw.has_method("spawn_floating_text_server"):
		mw.call("spawn_floating_text_server", turret.global_position + Vector3(0.0, 1.5, 0.0), "FOCO: %s" % turret.get_target_priority_label(), Color(0.32, 0.90, 1.0))
	return {"success": true, "reason": &"", "priority": turret.target_priority}


@rpc("any_peer", "call_local", "reliable")
func request_dismantle_nearest_structure() -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = 1
	var res: Dictionary = try_dismantle_nearest_structure_server(sender_id)
	_notify_build_result_rpc.rpc_id(sender_id, bool(res.get("success", false)), res.get("reason", &""))


func try_dismantle_nearest_structure_server(peer_id: int) -> Dictionary:
	if not NetworkManager.is_host() or _structures_container == null:
		return {"success": false, "reason": &"missing_systems"}
	var mw := get_tree().get_first_node_in_group(&"match_world")
	if mw == null:
		return {"success": false, "reason": &"missing_world"}
	var player := mw.get_node_or_null("PlayersContainer/Player_%d" % peer_id) as PlayerSoldier
	if player == null or player.life_state != PlayerSoldier.LifeState.ALIVE:
		return {"success": false, "reason": &"player_unavailable"}
	var target_s: DefenseStructure = player.find_nearest_owned_structure(5.2)
	if target_s == null:
		return {"success": false, "reason": &"no_owned_structure"}
	return try_dismantle_structure_server(peer_id, target_s)


func try_dismantle_structure_by_uid_server(peer_id: int, structure_uid: int) -> Dictionary:
	if not NetworkManager.is_host() or _structures_container == null:
		return {"success": false, "reason": &"missing_systems"}
	for child: Node in _structures_container.get_children():
		var s := child as DefenseStructure
		if s != null and s.structure_uid == structure_uid:
			return try_dismantle_structure_server(peer_id, s)
	return {"success": false, "reason": &"structure_not_found"}


func try_dismantle_structure_server(peer_id: int, structure: DefenseStructure) -> Dictionary:
	if not NetworkManager.is_host():
		return {"success": false, "reason": &"not_host"}
	if not is_instance_valid(structure) or structure.is_queued_for_deletion() or structure.health <= 0.0:
		return {"success": false, "reason": &"structure_not_found"}
	if structure.owner_peer_id != peer_id:
		return {"success": false, "reason": &"not_owner"}
	if structure.operator_peer_id > 0:
		dismount_player_server(structure.operator_peer_id)
	var refund: int = structure.get_dismantle_refund()
	var pos: Vector3 = structure.global_position
	var uid: int = structure.structure_uid
	_economy_manager.award_scrap(peer_id, refund, &"dismantle_refund", pos)
	if _nav_validator != null:
		_nav_validator.unregister_structure(uid)
	structure.queue_free()
	if _map_node != null:
		_map_node.rebake_navigation_async()
	_broadcast_structure_event_rpc.rpc(&"dismantled", pos, peer_id)
	return {"success": true, "reason": &"", "refund": refund}


func on_structure_destroyed_server(structure: DefenseStructure) -> void:
	if not NetworkManager.is_host() or structure == null:
		return
	if _nav_validator != null:
		_nav_validator.unregister_structure(structure.structure_uid)
	if _map_node != null:
		_map_node.rebake_navigation_async()
	_broadcast_structure_event_rpc.rpc(&"destroyed", structure.global_position, structure.owner_peer_id)


func _find_structure_data(structure_id: StringName) -> StructureData:
	for s_data: StructureData in structure_catalog:
		if s_data != null and s_data.id == structure_id:
			return s_data
	return null


func _refresh_preview_dimensions() -> void:
	var s_data: StructureData = get_selected_structure_data()
	if s_data == null or _preview_box == null or _preview_ring == null:
		return

	var box := _preview_box.mesh as BoxMesh
	if box != null:
		box.size = Vector3(maxf(1.2, s_data.footprint_size.x * 0.85), 1.6, maxf(1.2, s_data.footprint_size.y * 0.85))

	_preview_ring.visible = s_data.attack_range > 0.5
	if s_data.attack_range > 0.5:
		var cyl := _preview_ring.mesh as CylinderMesh
		if cyl != null:
			cyl.top_radius = s_data.attack_range
			cyl.bottom_radius = s_data.attack_range


func compute_fps_build_target(local_player: PlayerSoldier) -> Vector3:
	if local_player == null:
		return Vector3.ZERO
	var eye_origin: Vector3 = local_player.global_position + Vector3(0.0, PlayerSoldier.FPS_EYE_HEIGHT, 0.0)
	var fwd_dir: Vector3 = PlayerSoldier.compute_fps_forward_dir(local_player.fps_yaw_rad, local_player.fps_pitch_rad)
	var flat_fwd := Vector3(fwd_dir.x, 0.0, fwd_dir.z)
	if flat_fwd.length_squared() < 0.0001:
		flat_fwd = Vector3.FORWARD
	else:
		flat_fwd = flat_fwd.normalized()

	var target: Vector3 = local_player.global_position + flat_fwd * 8.0
	var hit_found: bool = false
	if local_player.is_inside_tree():
		var w3d := local_player.get_world_3d()
		if w3d != null and w3d.direct_space_state != null:
			var q := PhysicsRayQueryParameters3D.create(eye_origin, eye_origin + fwd_dir * 18.0, 1)
			q.collide_with_areas = false
			q.collide_with_bodies = true
			q.exclude = [local_player.get_rid()]
			var hit_3d: Dictionary = w3d.direct_space_state.intersect_ray(q)
			if not hit_3d.is_empty():
				var hit_n: Vector3 = hit_3d.get("normal", Vector3.UP) as Vector3
				if hit_n.y >= 0.45:
					target = hit_3d["position"] as Vector3
					hit_found = true

	if not hit_found:
		var floor_plane := Plane(Vector3.UP, local_player.global_position.y)
		var plane_hit: Variant = floor_plane.intersects_ray(eye_origin, fwd_dir)
		if plane_hit is Vector3:
			var ph := plane_hit as Vector3
			if (ph - eye_origin).dot(fwd_dir) > 0.0:
				target = ph

	var flat_off := Vector3(target.x - local_player.global_position.x, 0.0, target.z - local_player.global_position.z)
	var hdist: float = flat_off.length()
	if hdist < 0.05:
		flat_off = flat_fwd * 4.0
	elif hdist < 2.6:
		flat_off = flat_off.normalized() * 2.6
	elif hdist > 14.0:
		flat_off = flat_off.normalized() * 14.0
	return Vector3(local_player.global_position.x + flat_off.x, target.y, local_player.global_position.z + flat_off.z)


func _update_preview_transform(local_player: PlayerSoldier) -> void:
	var s_data: StructureData = get_selected_structure_data()
	if _preview_root == null or s_data == null or _map_node == null:
		return

	var target: Vector3 = compute_fps_build_target(local_player) if local_player.is_fps_mode() else local_player.get_aim_world_position()
	var offset: Vector3 = target - local_player.global_position
	offset.y = 0.0
	if offset.length() > 14.0:
		target = local_player.global_position + offset.normalized() * 14.0

	var snap_res: Dictionary = snap_build_position(target)
	_preview_pos = snap_res["pos"]
	_preview_root.global_position = _preview_pos

	var eff_cost: int = get_effective_build_cost(local_player.peer_id, s_data)
	var counts: Dictionary = get_player_structure_counts(local_player.peer_id)
	var under_cap: bool = (int(counts["barriers"]) < int(counts["max_barriers"])) if s_data.id == &"defense_barrier" else (int(counts["turrets"]) < int(counts["max_turrets"]))
	var has_money: bool = _economy_manager != null and _economy_manager.can_afford(local_player.peer_id, eff_cost)
	var nav_ok: bool = true
	if _nav_validator != null:
		var check: Dictionary = _nav_validator.can_place_structure(
			_preview_pos,
			s_data.footprint_size,
			_map_node.core_spawn_position,
			_map_node.enemy_spawn_points
		)
		nav_ok = bool(check.get("valid", false))

	var within_defense_area: bool = _map_node.layout_variant != ExpeditionLaboratory.MAP_ID or ExpeditionLaboratory.is_defense_position(_preview_pos)
	if _map_node.layout_variant == BunkerWoods.MAP_ID:
		within_defense_area = BunkerWoods.can_build_at(target) and BunkerWoods.can_build_at(_preview_pos)
	_preview_valid = under_cap and has_money and nav_ok and within_defense_area
	if _preview_mat != null:
		if _preview_valid:
			if s_data.supports_manual_control and has_bastion_at(_preview_pos):
				_preview_mat.albedo_color = Color(0.23, 0.83, 1.0, 0.56)
			elif bool(snap_res["snapped_to_pad"]):
				var pulse: float = 0.48 + 0.16 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.01))
				_preview_mat.albedo_color = Color(0.18, 1.0, 0.78, pulse)
			else:
				_preview_mat.albedo_color = Color(0.2, 0.95, 0.45, 0.45)
		else:
			_preview_mat.albedo_color = Color(1.0, 0.25, 0.25, 0.45)


func _create_preview_visual() -> void:
	_preview_root = Node3D.new()
	_preview_root.visible = false
	add_child(_preview_root)

	_preview_mat = StandardMaterial3D.new()
	_preview_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_preview_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_preview_mat.albedo_color = Color(0.2, 0.95, 0.45, 0.45)

	_preview_box = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(1.8, 1.6, 1.8)
	_preview_box.mesh = box
	_preview_box.position = Vector3(0.0, 0.8, 0.0)
	_preview_box.material_override = _preview_mat
	_preview_root.add_child(_preview_box)

	_preview_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 18.0
	cyl.bottom_radius = 18.0
	cyl.height = 0.06
	_preview_ring.mesh = cyl
	_preview_ring.position = Vector3(0.0, 0.05, 0.0)
	var ring_mat := StandardMaterial3D.new()
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(0.3, 0.85, 1.0, 0.12)
	_preview_ring.material_override = ring_mat
	_preview_root.add_child(_preview_ring)


func _get_local_player() -> PlayerSoldier:
	var local_id: int = NetworkManager.get_local_peer_id()
	for node: Node in get_tree().get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p != null and p.peer_id == local_id:
			return p
	return null


@rpc("authority", "call_local", "reliable")
func _notify_build_result_rpc(success: bool, reason: StringName) -> void:
	build_feedback.emit(success, reason)


@rpc("authority", "call_local", "reliable")
func _broadcast_structure_event_rpc(event_type: StringName, world_pos: Vector3, owner_peer_id: int) -> void:
	EventBus.structure_event.emit(event_type, world_pos, owner_peer_id)
