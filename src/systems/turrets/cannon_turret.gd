class_name CannonTurret
extends "res://src/systems/turrets/ballistic_turret.gd"
## Torreta de Canhão: disparos lentos de alto dano explosivo (ideal contra Brutamontes).

func _on_structure_ready() -> void:
	if structure_data == null:
		structure_data = load("res://src/data/resources/structures/cannon_turret.tres") as StructureData
	if NetworkManager.is_host():
		target_priority = TargetPriority.STRONGEST
