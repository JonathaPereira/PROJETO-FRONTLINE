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
