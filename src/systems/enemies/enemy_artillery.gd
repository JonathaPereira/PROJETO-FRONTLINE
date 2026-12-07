class_name EnemyArtillery
extends EnemyBase
## Inimigo da categoria Artilheiro: ataca à distância buscando linha de visão sobre jogadores e torretas.


func _on_enemy_ready() -> void:
	uses_ranged_attack = true
	if enemy_data == null:
		enemy_data = load("res://src/data/resources/enemies/enemy_artillery.tres") as EnemyData
		if enemy_data != null:
			max_health = enemy_data.max_health
			health = max_health

const RETREAT_DISTANCE: float = 5.3


func _allows_attack(distance: float) -> bool:
	return not (_current_target is PlayerSoldier and distance < RETREAT_DISTANCE)


func _score_candidate(candidate: Node3D, base_priority: float, recent_threat: bool) -> float:
	var score: float = super._score_candidate(candidate, base_priority, recent_threat)
	if candidate is PlayerSoldier and global_position.distance_to(candidate.global_position) < RETREAT_DISTANCE:
		score += 1.25
	return score


func _navigation_goal(target: Node3D) -> Vector3:
	var offset: Vector3 = global_position - target.global_position
	offset.y = 0.0
	if target is PlayerSoldier and offset.length_squared() < RETREAT_DISTANCE * RETREAT_DISTANCE:
		var away: Vector3 = offset.normalized()
		var fallback: Vector3 = global_position + away * 4.5
		if nav_agent == null:
			return fallback
		var nav_map: RID = nav_agent.get_navigation_map()
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			for turn: float in [0.0, -0.72, 0.72]:
				var desired: Vector3 = global_position + away.rotated(Vector3.UP, turn) * 4.5
				var nearest: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, desired)
				if absf(nearest.y - global_position.y) < 1.25 and nearest.distance_to(desired) < 1.7:
					return nearest
		return fallback
	return target.global_position
