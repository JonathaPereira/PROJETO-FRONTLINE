class_name EnemySupport
extends EnemyBase
## Unidade de Suporte Tático (GDD Seção 10.1):
## Cura aliados próximos em campo e emite pulsos EMP que reduzem temporariamente a cadência das torretas.

const SUPPORT_PULSE_INTERVAL: float = 3.8
const HEAL_RADIUS: float = 7.5
const HEAL_AMOUNT: float = 20.0
const EMP_RADIUS: float = 8.5
const EMP_DURATION: float = 2.6

var _pulse_timer: float = 2.2
var _pulse_windup: float = 0.0
var _pulse_center: Vector3
var _escort: EnemyBase


func _on_enemy_ready() -> void:
	if enemy_data == null:
		enemy_data = load("res://src/data/resources/enemies/enemy_support.tres") as EnemyData
		if enemy_data != null:
			max_health = enemy_data.max_health
			health = max_health
	if _hp_bar != null:
		_hp_bar.position = Vector3(0.0, 2.35, 0.0)
		_hp_bar.setup(1.4, Color(0.55, 0.65, 1.0))


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	if not NetworkManager.is_host() or _is_dead:
		return

	if _pulse_windup > 0.0:
		_pulse_windup -= delta
		if _pulse_windup <= 0.0:
			trigger_support_pulse(_pulse_center)
		return

	_pulse_timer -= delta
	if _pulse_timer <= 0.0:
		if not _has_support_targets():
			_pulse_timer = 0.55
			return
		_pulse_timer = SUPPORT_PULSE_INTERVAL
		_pulse_windup = 0.70
		_pulse_center = global_position
		_warn_attack(_pulse_center, EMP_RADIUS, _pulse_windup, Color(0.59, 0.46, 1.0))


func _select_best_target() -> Node3D:
	_escort = _choose_escort()
	return super._select_best_target()


func _choose_escort() -> EnemyBase:
	var best: EnemyBase
	var best_score: float = 0.0
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ally := node as EnemyBase
		if ally == null or ally == self or ally.health <= 0.0:
			continue
		var distance: float = global_position.distance_to(ally.global_position)
		if distance > 25.0:
			continue
		var priority: float = 2.7 if ally is EnemyBoss else (1.6 if ally is EnemyBrute else 0.0)
		priority += (1.0 - ally.health / maxf(ally.max_health, 1.0)) * 1.8
		var score: float = priority - distance * 0.037
		if score > best_score:
			best = ally
			best_score = score
	return best


func _allows_attack(_distance: float) -> bool:
	return not is_instance_valid(_escort) or global_position.distance_squared_to(_escort.global_position) < 21.0


func _navigation_goal(target: Node3D) -> Vector3:
	if is_instance_valid(_escort) and _escort.health > 0.0:
		var offset: Vector3 = global_position - _escort.global_position
		offset.y = 0.0
		if offset.length_squared() >= 21.0:
			return _escort.global_position + offset.normalized() * 3.6
	return target.global_position


func _has_support_targets() -> bool:
	for node: Node in get_tree().get_nodes_in_group(&"structures"):
		var tower := node as DefenseStructure
		if tower != null and not tower is DefenseBarrier and tower.health > 0.0 and tower.emp_jammed_timer <= 0.0:
			if global_position.distance_squared_to(tower.global_position) <= EMP_RADIUS * EMP_RADIUS:
				return true
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ally := node as EnemyBase
		if ally != null and ally != self and ally.health > 0.0 and ally.max_health - ally.health >= 8.0:
			if global_position.distance_squared_to(ally.global_position) <= HEAL_RADIUS * HEAL_RADIUS:
				return true
	return false


func trigger_support_pulse(warned_center: Vector3 = Vector3.INF) -> void:
	if not NetworkManager.is_host() or _is_dead:
		return
	var center: Vector3 = warned_center if warned_center.is_finite() else global_position
	var affected: bool = false

	# 1. Cura aliados inimigos proximos
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ally := node as EnemyBase
		if ally == null or ally == self or ally.health <= 0.0:
			continue
		if ally.global_position.distance_to(center) <= HEAL_RADIUS:
			var before: float = ally.health
			ally.health = minf(ally.max_health, ally.health + HEAL_AMOUNT)
			if ally.health > before:
				affected = true

	# 2. Aplica interferencia EMP em torretas defensivas proximas
	for s_node: Node in get_tree().get_nodes_in_group(&"structures"):
		var ds := s_node as DefenseStructure
		if ds == null or ds.health <= 0.0 or ds is DefenseBarrier:
			continue
		if ds.global_position.distance_to(center) <= EMP_RADIUS:
			ds.apply_emp_jam(EMP_DURATION)
			affected = true

	if affected:
		var mw := get_tree().get_first_node_in_group(&"match_world")
		if mw != null:
			if mw.has_method("spawn_floating_text_server"):
				mw.call("spawn_floating_text_server", center + Vector3(0.0, 1.8, 0.0), "PULSO EMP + CURA!", Color(0.62, 0.52, 1.0))
			if mw.has_method("_spawn_explosion_vfx_rpc"):
				mw._spawn_explosion_vfx_rpc.rpc(center + Vector3(0.0, 0.5, 0.0), EMP_RADIUS * 0.72, Color(0.52, 0.42, 1.0, 0.58), &"enemy_support")
