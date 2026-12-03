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

	_pulse_timer -= delta
	if _pulse_timer <= 0.0:
		_pulse_timer = SUPPORT_PULSE_INTERVAL
		trigger_support_pulse()


func trigger_support_pulse() -> void:
	if not NetworkManager.is_host() or _is_dead:
		return
	var affected: bool = false

	# 1. Cura aliados inimigos proximos
	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var ally := node as EnemyBase
		if ally == null or ally == self or ally.health <= 0.0:
			continue
		if ally.global_position.distance_to(global_position) <= HEAL_RADIUS:
			var before: float = ally.health
			ally.health = minf(ally.max_health, ally.health + HEAL_AMOUNT)
			if ally.health > before:
				affected = true

	# 2. Aplica interferencia EMP em torretas defensivas proximas
	for s_node: Node in get_tree().get_nodes_in_group(&"structures"):
		var ds := s_node as DefenseStructure
		if ds == null or ds.health <= 0.0 or ds is DefenseBarrier:
			continue
		if ds.global_position.distance_to(global_position) <= EMP_RADIUS:
			ds.apply_emp_jam(EMP_DURATION)
			affected = true

	if affected:
		var mw := get_tree().get_first_node_in_group(&"match_world")
		if mw != null:
			if mw.has_method("spawn_floating_text_server"):
				mw.call("spawn_floating_text_server", global_position + Vector3(0.0, 1.8, 0.0), "PULSO EMP + CURA!", Color(0.62, 0.52, 1.0))
			if mw.has_method("_spawn_explosion_vfx_rpc"):
				mw._spawn_explosion_vfx_rpc.rpc(global_position + Vector3(0.0, 0.5, 0.0), EMP_RADIUS * 0.72, Color(0.52, 0.42, 1.0, 0.58))
