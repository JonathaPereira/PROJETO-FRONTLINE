class_name EnemyRunner
extends EnemyBase
## Inimigo da categoria Corredor: alta velocidade, tenta atravessar linhas até o CORE ou jogadores isolados.


func _on_enemy_ready() -> void:
	if enemy_data == null:
		enemy_data = load("res://src/data/resources/enemies/enemy_runner.tres") as EnemyData
		if enemy_data != null:
			max_health = enemy_data.max_health
			health = max_health
