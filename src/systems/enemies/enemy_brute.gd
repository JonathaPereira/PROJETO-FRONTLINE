class_name EnemyBrute
extends EnemyBase
## Inimigo da categoria Brutamonte: alta resistência e dano elevado contra barreiras e torretas.


func _on_enemy_ready() -> void:
	if enemy_data == null:
		enemy_data = load("res://src/data/resources/enemies/enemy_brute.tres") as EnemyData
		if enemy_data != null:
			max_health = enemy_data.max_health
			health = max_health
