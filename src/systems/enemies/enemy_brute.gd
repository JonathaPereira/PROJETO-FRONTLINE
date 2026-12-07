class_name EnemyBrute
extends EnemyBase
## Inimigo da categoria Brutamonte: alta resistência e dano elevado contra barreiras e torretas.


func _on_enemy_ready() -> void:
	if enemy_data == null:
		enemy_data = load("res://src/data/resources/enemies/enemy_brute.tres") as EnemyData
		if enemy_data != null:
			max_health = enemy_data.max_health
			health = max_health

func _score_candidate(candidate: Node3D, base_priority: float, recent_threat: bool) -> float:
	var score: float = super._score_candidate(candidate, base_priority, recent_threat)
	if candidate is DefenseStructure and global_position.distance_to(candidate.global_position) < 13.0:
		score += 2.15 if candidate is DefenseBarrier else 1.25
	return score
