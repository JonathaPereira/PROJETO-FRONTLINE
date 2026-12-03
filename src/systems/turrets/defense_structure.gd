class_name DefenseStructure
extends StaticBody3D
## Classe base para estruturas defensivas (Etapa 5 — suporte a cartas roguelike e upgrades Lv 1->3).

enum TargetPriority {
	CLOSEST_TO_CORE,
	NEAREST,
	STRONGEST,
}

const MASK_LOS: int = 1 | 2 # world_static + cover
const OVERCLOCK_DURATION: float = 6.0
const OVERCLOCK_RATE_MULTIPLIER: float = 1.5
const MAX_UPGRADE_LEVEL: int = 5

@export var structure_data: StructureData = null

var structure_uid: int = 0
var owner_peer_id: int = 1
var upgrade_level: int = 1
var max_health: float = 180.0
var health: float = 180.0
var turret_yaw: float = 0.0
var overclock_remaining: float = 0.0
var overclock_cooldown_left: float = 0.0
var target_priority: int = TargetPriority.CLOSEST_TO_CORE
var emp_jammed_timer: float = 0.0
var total_scrap_invested: int = 0
var operator_peer_id: int = 0

var _base_max_health: float = 180.0
var _fire_cooldown: float = 0.0
var _is_destroyed: bool = false
var _hp_bar: WorldHPBar = null
var _upgrade_ring: MeshInstance3D = null
var _status_lbl: Label3D = null
var _last_visual_level: int = 0
var _recoil_offset: float = 0.0
var _muzzle_fx_timer: float = 0.0
var _turret_head_base_pos: Vector3 = Vector3.ZERO
var _muzzle_flash_mesh: MeshInstance3D = null
var _idle_scan_time: float = 0.0
var _barrel_group: Node3D = null
var _barrel_base_pos: Vector3 = Vector3.ZERO
var _muzzle_z_dist: float = 1.45
var _rig_data: Dictionary = {}
var _radar_dish: Node3D = null
var _tier5_orbit: Node3D = null
var _upgrade_pop_timer: float = 0.0

@onready var turret_head: Node3D = get_node_or_null("TurretHead")
@onready var server_sync: MultiplayerSynchronizer = get_node_or_null("ServerSync")


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.set_multiplayer_authority(1)
		var config := SceneReplicationConfig.new()
		config.add_property(^".:turret_yaw")
		config.property_set_replication_mode(^".:turret_yaw", SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		for prop: NodePath in [
			^".:health",
			^".:max_health",
			^".:owner_peer_id",
			^".:structure_uid",
			^".:upgrade_level",
			^".:overclock_remaining",
			^".:overclock_cooldown_left",
			^".:target_priority",
			^".:emp_jammed_timer",
			^".:operator_peer_id",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = config


func _ready() -> void:
	if structure_data != null:
		_base_max_health = structure_data.max_health
		max_health = _base_max_health
		health = max_health
	_on_structure_ready()
	if structure_data != null and not DisplayServer.get_name().to_lower().contains("headless"):
		_attach_realistic_structure_model()
	if structure_data != null and _base_max_health <= 180.0 and structure_data.max_health > 0.0:
		_base_max_health = structure_data.max_health
	_recompute_max_health(true)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		if turret_head != null:
			_turret_head_base_pos = turret_head.position
			if not (self is FreezeTurret) and not (self is DefenseBarrier):
				_muzzle_flash_mesh = MeshInstance3D.new()
				var fcone := CylinderMesh.new()
				fcone.top_radius = 0.015
				fcone.bottom_radius = 0.16 if (self is CannonTurret) else 0.10
				fcone.height = 0.56 if (self is CannonTurret) else 0.38
				_muzzle_flash_mesh.mesh = fcone
				_muzzle_flash_mesh.rotation.x = PI * 0.5
				_muzzle_flash_mesh.position = Vector3(0.0, 0.08, _muzzle_z_dist + 0.18)
				var fmat := StandardMaterial3D.new()
				fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				fmat.albedo_color = Color(1.65, 1.15, 0.38)
				_muzzle_flash_mesh.material_override = fmat
				_muzzle_flash_mesh.visible = false
				turret_head.add_child(_muzzle_flash_mesh)

		_hp_bar = WorldHPBar.new()
		_hp_bar.position = Vector3(0.0, 2.4, 0.0)
		add_child(_hp_bar)
		_hp_bar.setup(1.5, Color(0.25, 0.85, 1.0))

		_upgrade_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.96
		torus.outer_radius = 1.03
		_upgrade_ring.mesh = torus
		_upgrade_ring.position = Vector3(0.0, 0.10, 0.0)
		_upgrade_ring.visible = false
		add_child(_upgrade_ring)

		if not (self is DefenseBarrier):
			_status_lbl = Label3D.new()
			_status_lbl.position = Vector3(0.0, 2.75, 0.0)
			_status_lbl.pixel_size = 0.0085
			_status_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			_status_lbl.no_depth_test = true
			_status_lbl.font_size = 18
			add_child(_status_lbl)
	_update_visuals(0.0)


func _attach_realistic_structure_model() -> void:
	if structure_data == null:
		return
	var sid: StringName = structure_data.id
	if sid == &"defense_barrier":
		var inbox_bar: String = InboxAssetLoader.find_model_override(&"turrets", ["defense_barrier", "barrier"], false)
		var bar_path: String = inbox_bar if not inbox_bar.is_empty() else "res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
		var bar_fit := AssetSwapHelper.attach_fitted_model(
			self,
			bar_path,
			Vector3(maxf(2.4, structure_data.footprint_size.x), 1.35, maxf(1.0, structure_data.footprint_size.y)),
			false,
			0.0,
			0.0
		)
		if bar_fit != null:
			IndustrialRigBuilder.tint_fortified_barrier_pbr(bar_fit)
			for child: Node in get_children():
				if child is MeshInstance3D and child != _upgrade_ring:
					(child as MeshInstance3D).visible = false
		return

	if turret_head == null:
		return
	var rig: Dictionary = IndustrialRigBuilder.build_turret_assembly(self, sid)
	_rig_data = rig
	if not rig.is_empty():
		_barrel_group = rig.get("barrel_group", null) as Node3D
		if _barrel_group != null:
			_barrel_base_pos = _barrel_group.position
		_muzzle_z_dist = float(rig.get("muzzle_z", 1.90 if (self is CannonTurret) else 1.50))
		_radar_dish = rig.get("radar_dish", null) as Node3D
		_tier5_orbit = rig.get("tier5_orbit", null) as Node3D
	if sid == &"freeze_turret":
		var aura := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 1.95
		disc.bottom_radius = 2.10
		disc.height = 0.03
		aura.mesh = disc
		aura.position = Vector3(0.0, 0.06, 0.0)
		var amat := StandardMaterial3D.new()
		amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		amat.albedo_color = Color(0.28, 0.88, 1.0, 0.16)
		aura.material_override = amat
		add_child(aura)


func _on_structure_ready() -> void:
	pass


func setup_owner(p_uid: int, p_owner_peer_id: int) -> void:
	structure_uid = p_uid
	owner_peer_id = p_owner_peer_id
	_recompute_max_health(true)


func _process(delta: float) -> void:
	_update_visuals(delta)


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_host() or _is_destroyed:
		return

	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	overclock_remaining = maxf(0.0, overclock_remaining - delta)
	overclock_cooldown_left = maxf(0.0, overclock_cooldown_left - delta)
	emp_jammed_timer = maxf(0.0, emp_jammed_timer - delta)
	_tick_structure_behavior(delta)


func _tick_structure_behavior(_delta: float) -> void:
	pass


func apply_damage(amount: float, _attacker_peer_id: int = 0, _source_type: StringName = &"enemy") -> void:
	if not NetworkManager.is_host() or _is_destroyed or health <= 0.0 or amount <= 0.0:
		return
	health = maxf(0.0, health - amount)
	if health <= 0.0:
		_is_destroyed = true
		var match_world := get_tree().get_first_node_in_group(&"match_world")
		if operator_peer_id > 0 and match_world != null and match_world.get("building_manager") != null:
			match_world.building_manager.dismount_player_server(operator_peer_id)
		if match_world != null and match_world.has_method("on_structure_destroyed"):
			match_world.call("on_structure_destroyed", self)
		queue_free()


func supports_manual_control() -> bool:
	return not _is_destroyed and structure_data != null and structure_data.supports_manual_control


func is_manually_controlled() -> bool:
	return operator_peer_id > 0


func set_operator_server(peer_id: int) -> void:
	if NetworkManager.is_host():
		operator_peer_id = peer_id


func _tick_manual_control(_delta: float) -> void:
	pass


func _get_operator_player() -> PlayerSoldier:
	if operator_peer_id <= 0 or not is_inside_tree():
		return null
	var mw := get_tree().get_first_node_in_group(&"match_world")
	if mw == null:
		return null
	return mw.get_node_or_null("PlayersContainer/Player_%d" % operator_peer_id) as PlayerSoldier


func repair_structure(amount: float) -> float:
	if not NetworkManager.is_host() or _is_destroyed or amount <= 0.0 or health >= max_health:
		return 0.0
	var prev: float = health
	health = minf(max_health, health + amount)
	return health - prev


func needs_repair() -> bool:
	return not _is_destroyed and health < max_health


func can_upgrade() -> bool:
	return not _is_destroyed and upgrade_level < MAX_UPGRADE_LEVEL


func get_upgrade_cost() -> int:
	if upgrade_level >= MAX_UPGRADE_LEVEL:
		return 0
	var base_cost: float = float(structure_data.scrap_cost if structure_data != null else 40)
	var factor: float = 0.75
	if upgrade_level == 2:
		factor = 1.15
	elif upgrade_level == 3:
		factor = 1.65
	elif upgrade_level >= 4:
		factor = 2.40
	return int(round(base_cost * factor))


func apply_upgrade() -> bool:
	if not NetworkManager.is_host() or not can_upgrade():
		return false
	upgrade_level += 1
	var old_max: float = max_health
	_recompute_max_health(false)
	health = minf(max_health, health + maxf(25.0, max_health - old_max))
	EventBus.structure_event.emit(&"upgraded", global_position, owner_peer_id)
	return true


func supports_overclock() -> bool:
	return structure_data != null and structure_data.overload_cooldown > 0.0


func can_overclock() -> bool:
	return (
		not _is_destroyed
		and supports_overclock()
		and overclock_remaining <= 0.0
		and overclock_cooldown_left <= 0.0
	)


func activate_overclock() -> bool:
	if not NetworkManager.is_host() or not can_overclock():
		return false
	overclock_remaining = OVERCLOCK_DURATION
	overclock_cooldown_left = get_effective_overload_cooldown()
	return true


func cycle_target_priority() -> void:
	if not NetworkManager.is_host():
		return
	target_priority = (target_priority + 1) % 3


func get_target_priority_label() -> String:
	match target_priority:
		TargetPriority.NEAREST:
			return "PRÓXIMO"
		TargetPriority.STRONGEST:
			return "MAIS FORTE"
		_:
			return "CORE"


func apply_emp_jam(duration: float) -> void:
	if NetworkManager.is_host() and not _is_destroyed:
		emp_jammed_timer = maxf(emp_jammed_timer, duration)


func get_dismantle_refund() -> int:
	var invested: int = total_scrap_invested
	if invested <= 0 and structure_data != null:
		invested = structure_data.scrap_cost
	return maxi(10, roundi(float(invested) * 0.60))


func _get_owner_stat(stat_key: StringName, base_val: float) -> float:
	if not is_inside_tree():
		return base_val
	var tree: SceneTree = get_tree()
	if tree == null:
		return base_val
	var match_world := tree.get_first_node_in_group(&"match_world")
	if match_world == null:
		return base_val
	var rogue := match_world.get_node_or_null("MatchSystems/RoguelikeManager") as RoguelikeManager
	if rogue == null:
		return base_val
	return rogue.get_player_stat(owner_peer_id, &"turret", stat_key, base_val)


func _recompute_max_health(refill: bool) -> void:
	var level_hp_mult: float = 1.0 + 0.30 * float(maxi(0, upgrade_level - 1))
	var card_mult: float = _get_owner_stat(&"max_hp_mult", 1.0)
	max_health = round(_base_max_health * level_hp_mult * card_mult)
	if refill:
		health = max_health


func get_effective_damage() -> float:
	var base_dmg: float = structure_data.base_damage if structure_data != null else 16.0
	var lvl_mult: float = 1.0 + 0.16 * float(maxi(0, upgrade_level - 1))
	var dmg: float = _get_owner_stat(&"damage_mult", base_dmg * lvl_mult)
	if operator_peer_id > 0:
		dmg *= 1.15
	return dmg


func get_effective_range() -> float:
	var base_rng: float = structure_data.attack_range if structure_data != null else 18.0
	var lvl_mult: float = 1.0 + 0.09 * float(maxi(0, upgrade_level - 1))
	return _get_owner_stat(&"range_mult", base_rng * lvl_mult)


func get_effective_fire_rate() -> float:
	var base_rate: float = structure_data.fire_rate if structure_data != null else 1.0
	var lvl_mult: float = 1.0 + 0.08 * float(maxi(0, upgrade_level - 1))
	var rate: float = _get_owner_stat(&"fire_rate_mult", base_rate * lvl_mult)
	if overclock_remaining > 0.0:
		rate *= OVERCLOCK_RATE_MULTIPLIER
	if operator_peer_id > 0:
		rate *= 1.30
	if emp_jammed_timer > 0.0:
		rate *= 0.50
	return rate


func get_effective_overload_cooldown() -> float:
	var base_cd: float = structure_data.overload_cooldown if structure_data != null else 18.0
	return maxf(4.0, _get_owner_stat(&"overload_cd_mult", base_cd))


func has_shock_tag() -> bool:
	if not is_inside_tree():
		return false
	var tree: SceneTree = get_tree()
	if tree == null:
		return false
	var match_world := tree.get_first_node_in_group(&"match_world")
	if match_world == null:
		return false
	var rogue := match_world.get_node_or_null("MatchSystems/RoguelikeManager") as RoguelikeManager
	return rogue != null and rogue.player_has_tag(owner_peer_id, &"turret_shock")


func _acquire_target() -> Node3D:
	var max_range: float = get_effective_range()
	var best: Node3D = null
	var best_metric: float = -999999.0

	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as EnemyBase
		if enemy == null or enemy.health <= 0.0:
			continue
		var dist: float = global_position.distance_to(enemy.global_position)
		if dist > max_range:
			continue
		if not _has_line_of_sight(enemy):
			continue

		var metric: float = 0.0
		match target_priority:
			TargetPriority.CLOSEST_TO_CORE:
				metric = -enemy.global_position.length()
			TargetPriority.NEAREST:
				metric = -dist
			TargetPriority.STRONGEST:
				metric = enemy.health * 10.0 - dist * 0.5
		if metric > best_metric:
			best_metric = metric
			best = enemy
	return best


func _has_line_of_sight(target: Node3D) -> bool:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var from_pos: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
	var to_pos: Vector3 = target.global_position + Vector3(0.0, 0.85, 0.0)
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos, MASK_LOS)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.exclude = [get_rid()]
	var hit: Dictionary = space_state.intersect_ray(query)
	return hit.is_empty()


func _update_visuals(delta: float = 0.0) -> void:
	if _recoil_offset > 0.0:
		_recoil_offset = maxf(0.0, _recoil_offset - delta * 2.2)
	if _muzzle_fx_timer > 0.0:
		_muzzle_fx_timer = maxf(0.0, _muzzle_fx_timer - delta)
	if _upgrade_pop_timer > 0.0:
		_upgrade_pop_timer = maxf(0.0, _upgrade_pop_timer - delta)
	if turret_head != null:
		turret_head.rotation.y = turret_yaw
		var kick_dir := Vector3(sin(turret_yaw), 0.0, cos(turret_yaw))
		var head_kick: float = _recoil_offset * 0.22 if _barrel_group != null else _recoil_offset
		turret_head.position = _turret_head_base_pos - kick_dir * head_kick
		if _upgrade_pop_timer > 0.0:
			var base_s: float = 1.0 + 0.055 * float(clampi(upgrade_level - 1, 0, 4))
			var pop: float = 1.0 + sin((_upgrade_pop_timer / 0.35) * PI) * 0.16
			turret_head.scale = Vector3.ONE * (base_s * pop)
	if _barrel_group != null:
		_barrel_group.position = _barrel_base_pos - Vector3(0.0, 0.0, _recoil_offset * 1.15)
	if _radar_dish != null and _radar_dish.visible and delta > 0.0:
		_radar_dish.rotation.y += delta * 2.4
	if _tier5_orbit != null and _tier5_orbit.visible and delta > 0.0:
		_tier5_orbit.rotation.y -= delta * 2.8
	if _muzzle_flash_mesh != null:
		_muzzle_flash_mesh.visible = _muzzle_fx_timer > 0.0
	if _last_visual_level != upgrade_level:
		var was_live_upgrade: bool = _last_visual_level > 0 and upgrade_level > _last_visual_level
		_last_visual_level = upgrade_level
		if not _rig_data.is_empty():
			IndustrialRigBuilder.apply_turret_tier_visuals(_rig_data, turret_head, upgrade_level)
		if _hp_bar != null:
			_hp_bar.position.y = 2.4 + 0.16 * float(clampi(upgrade_level - 1, 0, 4))
		if _status_lbl != null:
			_status_lbl.position.y = 2.75 + 0.16 * float(clampi(upgrade_level - 1, 0, 4))
		if was_live_upgrade and not DisplayServer.get_name().to_lower().contains("headless"):
			_upgrade_pop_timer = 0.35
			var parent_u: Node = get_parent()
			if parent_u != null:
				var upg_sparks := HitSparkVFX.new()
				parent_u.add_child(upg_sparks)
				upg_sparks.setup(global_position + Vector3(0.0, 1.45, 0.0), Color(1.0, 0.85, 0.24), 10)
		if _upgrade_ring != null:
			_upgrade_ring.visible = upgrade_level >= 2
			if upgrade_level >= 2:
				var rmat := StandardMaterial3D.new()
				var sid_cur: StringName = structure_data.id if structure_data != null else &"auto_turret"
				var acc_cur: Dictionary = IndustrialRigBuilder.get_tier_accent_color(sid_cur, upgrade_level)
				var r_col: Color = acc_cur["color"] as Color
				var r_emit: float = clampf(float(acc_cur["energy"]) * 0.78, 0.9, 1.65)
				rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				rmat.albedo_color = Color(r_col.r, r_col.g, r_col.b, 0.75)
				rmat.emission_enabled = true
				rmat.emission = r_col
				rmat.emission_energy_multiplier = r_emit
				_upgrade_ring.material_override = rmat
	if _hp_bar != null:
		var ratio: float = health / maxf(1.0, max_health)
		var bar_col := Color(0.68, 0.45, 1.0) if emp_jammed_timer > 0.0 else (Color(1.0, 0.82, 0.20) if overclock_remaining > 0.0 else Color(0.25, 0.85, 1.0))
		_hp_bar.update_ratio(ratio, overclock_remaining > 0.0 or emp_jammed_timer > 0.0, bar_col)
	if _status_lbl != null:
		var romans: Array[String] = ["I", "II", "III", "IV", "V"]
		var mk_str: String = romans[clampi(upgrade_level - 1, 0, 4)]
		if emp_jammed_timer > 0.0:
			_status_lbl.text = "EMP! -50%"
			_status_lbl.modulate = Color(0.75, 0.48, 1.0)
		elif operator_peer_id > 0:
			_status_lbl.text = "MANUAL [P%d] • MK.%s" % [operator_peer_id, mk_str]
			_status_lbl.modulate = Color(1.0, 0.82, 0.22)
		else:
			_status_lbl.text = "MK.%s • FOCO: %s" % [mk_str, get_target_priority_label()]
			_status_lbl.modulate = Color(1.0, 0.85, 0.35) if upgrade_level >= 3 else Color(0.75, 0.90, 1.0, 0.85)


@rpc("authority", "call_local", "unreliable")
func _trigger_turret_fire_fx_rpc(kick: float, flash_color: Color, is_cannon: bool) -> void:
	_recoil_offset = kick
	_muzzle_fx_timer = 0.09
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _muzzle_flash_mesh != null and _muzzle_flash_mesh.material_override is StandardMaterial3D:
		(_muzzle_flash_mesh.material_override as StandardMaterial3D).albedo_color = flash_color * 1.4
	var muzzle_world: Vector3 = global_position + Vector3(sin(turret_yaw), 0.0, cos(turret_yaw)) * _muzzle_z_dist + Vector3(0.0, 1.38, 0.0)
	var parent_n: Node = get_parent()
	if parent_n != null:
		if is_cannon:
			var blast := ExplosionVFX.new()
			parent_n.add_child(blast)
			blast.setup(muzzle_world, 1.15, Color(flash_color.r, flash_color.g, flash_color.b, 0.72), 0.18)
		var sparks := HitSparkVFX.new()
		parent_n.add_child(sparks)
		sparks.setup(muzzle_world, flash_color, 5 if is_cannon else 3)
