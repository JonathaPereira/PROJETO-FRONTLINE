class_name EquipmentData
extends Resource
## Contrato de dados para equipamentos ativos nos 2 slots do jogador (DEC-010).

enum EquipmentType {
	GRENADE,
	TEMPORARY_SHIELD,
	DRONE,
	REPAIR_KIT,
	SUPPORT_DEVICE,
	JETPACK,
	PORTABLE_MINE,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var equipment_type: EquipmentType = EquipmentType.GRENADE
@export var tags: Array[StringName] = []

@export_group("Balanceamento (TBD)")
@export var scrap_cost: int = 0 # TBD
@export var cooldown: float = 0.0 # TBD
@export var max_charges: int = 0 # TBD
@export var duration: float = 0.0 # TBD
@export var effect_radius: float = 0.0 # TBD
@export var effect_power: float = 0.0 # TBD
