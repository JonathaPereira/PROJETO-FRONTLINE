class_name EnemyHorde
extends EnemyBase
## Inimigo da categoria Horda (Enxameador).


func _on_enemy_ready() -> void:
	if enemy_data == null:
		enemy_data = load("res://src/data/resources/enemies/enemy_horde.tres") as EnemyData
		if enemy_data != null:
			max_health = enemy_data.max_health
			health = max_health
