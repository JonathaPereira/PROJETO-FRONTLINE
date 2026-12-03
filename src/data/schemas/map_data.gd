class_name MapData
extends Resource
## Contrato de dados para mapas extensos, rotas e regras de missão (valores em TBD).

@export var id: StringName = &""
@export var display_name: String = ""
@export var scene_path: String = ""
@export var waves: Array[WaveData] = []

@export_group("Dimensões e CORE (TBD)")
@export var bounds_size: Vector2 = Vector2.ZERO # TBD (extensão XZ em metros)
@export var core_max_shield: float = 0.0 # TBD
@export var core_shield_regen_delay: float = 0.0 # TBD
@export var core_shield_regen_rate: float = 0.0 # TBD
@export var core_max_hull: float = 0.0 # TBD (sem regen passiva - DEC-004)
@export var starting_scrap_per_player: int = 0 # TBD
