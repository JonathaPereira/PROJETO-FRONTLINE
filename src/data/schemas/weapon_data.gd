class_name WeaponData
extends Resource
## Contrato de dados para armas modulares (valores de balanceamento em TBD).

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

@export_group("Balanceamento (TBD)")
@export var base_damage: float = 0.0 # TBD
@export var fire_rate: float = 0.0 # TBD (disparos/s)
@export var range_meters: float = 0.0 # TBD
@export var projectile_speed: float = 0.0 # TBD
@export var magazine_size: int = 0 # TBD
@export var reload_duration: float = 0.0 # TBD
@export var spread_degrees: float = 0.0 # TBD
@export var aoe_radius: float = 0.0 # TBD
