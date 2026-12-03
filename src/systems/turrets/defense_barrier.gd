class_name DefenseBarrier
extends DefenseStructure
## Barreira Defensiva: fortificação de alta resistência que canaliza hordas e bloqueia projéteis (layer 2 + 5).


func _on_structure_ready() -> void:
	if structure_data == null:
		structure_data = load("res://src/data/resources/structures/defense_barrier.tres") as StructureData
		if structure_data != null:
			max_health = structure_data.max_health
			health = max_health
	# Layer 2 (cover) + Layer 5 (structure) = 18: bloqueia projéteis aliados/inimigos e serve de cobertura real
	collision_layer = 2 | 16
	collision_mask = 0


func supports_overclock() -> bool:
	return false
