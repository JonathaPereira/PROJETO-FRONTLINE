class_name AutoTurret
extends "res://src/systems/turrets/ballistic_turret.gd"
## Torreta Metralhadora Automática: disparo contínuo versátil contra Horda e Corredores.


func _on_structure_ready() -> void:
	if structure_data == null:
		structure_data = load("res://src/data/resources/structures/auto_turret.tres") as StructureData
	if NetworkManager.is_host():
		target_priority = TargetPriority.CLOSEST_TO_CORE
