class_name StructureData
extends Resource
## Contrato de dados para estruturas defensivas construíveis (valores em TBD).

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

@export_group("Balanceamento (TBD)")
@export var scrap_cost: int = 0 # TBD
@export var max_health: float = 0.0 # TBD
@export var footprint_size: Vector2 = Vector2.ZERO # TBD (metros no plano XZ)
@export var base_damage: float = 0.0 # TBD
@export var attack_range: float = 0.0 # TBD
@export var fire_rate: float = 0.0 # TBD
@export var max_upgrade_level: int = 0 # TBD
@export var overload_cooldown: float = 0.0 # TBD
