class_name StructureData
extends Resource
## Contrato de dados para estruturas defensivas construíveis.

enum StructureType {
	TURRET,
	CONTROL_TURRET,
	ARTILLERY,
	TRAP_MINE,
	BARRIER,
	SHIELD_GENERATOR,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var structure_type: StructureType = StructureType.TURRET
@export var tags: Array[StringName] = []
@export var blocks_navigation: bool = false
@export var supports_manual_control: bool = false
@export var scene_path: String = ""

@export_group("Balanceamento")
@export var scrap_cost: int = 0
@export var additional_build_markup: float = 0.12
@export var max_health: float = 0.0
@export var footprint_size: Vector2 = Vector2.ZERO # Metros no plano XZ
@export var base_damage: float = 0.0
@export var attack_range: float = 0.0
@export var fire_rate: float = 0.0
@export_range(1, 5) var max_upgrade_level: int = 5
@export var overload_cooldown: float = 0.0
