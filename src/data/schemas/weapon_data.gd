class_name WeaponData
extends Resource
## Contrato de dados para armas modulares.

enum Category {
	CONVENTIONAL,
	HEAVY,
	ENERGY,
	SPECIAL,
}

enum FireMode {
	PROJECTILE,
	HITSCAN,
	BEAM,
	ARC_EXPLOSIVE,
	CONE_CONTINUOUS,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var category: Category = Category.CONVENTIONAL
@export var fire_mode: FireMode = FireMode.PROJECTILE
@export var tags: Array[StringName] = []

@export_group("Balanceamento")
@export var base_damage: float = 0.0
@export var fire_rate: float = 0.0 # Disparos por segundo
@export var range_meters: float = 0.0
@export var projectile_speed: float = 0.0
@export var magazine_size: int = 0
@export var reload_duration: float = 0.0
@export var spread_degrees: float = 0.0
@export var aoe_radius: float = 0.0
