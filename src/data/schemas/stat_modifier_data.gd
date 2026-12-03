class_name StatModifierData
extends Resource
## Descritor de modificação de atributo aplicado por cartas, sobrecargas ou equipamentos.

enum Operation {
	ADD_FLAT,
	ADD_PERCENT,
	MULTIPLY,
}

@export var target_domain: StringName = &"" # player, weapon, turret, core
@export var stat_key: StringName = &""
@export var operation: Operation = Operation.ADD_PERCENT
@export var value: float = 0.0 # TBD
@export var granted_tags: Array[StringName] = []
@export var required_tags: Array[StringName] = []
