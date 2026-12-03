class_name WaveData
extends Resource
## Contrato de dados para composição de ondas e spawns (valores em TBD).

@export var wave_index: int = 0 # TBD
@export var is_boss_wave: bool = false
@export var grants_card_reward: bool = false
@export var enemy_entries: Array[Dictionary] = [] # [{"enemy_id": StringName, "count": int, "spawn_delay": float}]

@export_group("Balanceamento (TBD)")
@export var preparation_duration: float = 0.0 # TBD
@export var completion_scrap_bonus: int = 0 # TBD
@export var player_count_multiplier_per_extra: float = 0.0 # TBD
