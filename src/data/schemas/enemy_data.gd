class_name EnemyData
extends Resource
## Contrato de dados para categorias e variantes de inimigos (valores em TBD).

enum EnemyCategory {
	HORDE,
	RUNNER,
	BRUTE,
	ARTILLERY,
	SUPPORT,
	BOSS,
	SABOTEUR,
	LEAPER,
	SHIELDBEARER,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var category: EnemyCategory = EnemyCategory.HORDE
@export var tags: Array[StringName] = []
@export var scene_path: String = ""

@export_group("Balanceamento (TBD)")
@export var max_health: float = 0.0 # TBD
@export var move_speed: float = 0.0 # TBD
@export var attack_damage: float = 0.0 # TBD
@export var structure_damage_multiplier: float = 0.0 # TBD
@export var attack_range: float = 0.0 # TBD
@export var attack_cooldown: float = 0.0 # TBD
@export var scrap_reward: int = 0 # TBD
@export var score_reward: int = 0 # TBD

@export_group("Pesos de IA (TBD)")
@export var priority_core: float = 0.0 # TBD
@export var priority_player: float = 0.0 # TBD
@export var priority_turret: float = 0.0 # TBD
@export var priority_barrier: float = 0.0 # TBD
