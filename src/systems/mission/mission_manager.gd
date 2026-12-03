class_name MissionManager
extends Node
## Controla condições de vitória e derrota da partida de forma autoritativa no Host.
## Regra aprovada (DEC-005): derrota imediata quando todos os jogadores morrerem (wipe_ends_match = true).

signal match_ended(victory: bool, reason: StringName, final_scoreboard: Array[Dictionary])

@export var wipe_ends_match: bool = true

var is_match_over: bool = false
var victory_result: bool = false
var end_reason: StringName = &""

var _core: CoreMachine = null
var _wave_director: WaveDirector = null
var _score_manager: ScoreManager = null


func setup(core: CoreMachine, wave_director: WaveDirector, score_manager: ScoreManager) -> void:
	_core = core
	_wave_director = wave_director
	_score_manager = score_manager

	if NetworkManager.is_host():
		if _core != null and not _core.core_destroyed.is_connected(_on_core_destroyed):
			_core.core_destroyed.connect(_on_core_destroyed)
		if _wave_director != null and not _wave_director.all_waves_completed.is_connected(_on_all_waves_completed):
			_wave_director.all_waves_completed.connect(_on_all_waves_completed)


func _process(_delta: float) -> void:
	if not NetworkManager.is_host() or is_match_over:
		return
	if wipe_ends_match and _are_all_players_incapacitated():
		_finish_match(false, &"team_wiped")


func _on_core_destroyed() -> void:
	if is_match_over:
		return
	_finish_match(false, &"core_destroyed")


func _on_all_waves_completed() -> void:
	if is_match_over:
		return
	if _core != null and _core.hull > 0.0:
		_finish_match(true, &"all_waves_cleared")
	else:
		_finish_match(false, &"core_destroyed")


func _are_all_players_incapacitated() -> bool:
	var players: Array[Node] = get_tree().get_nodes_in_group(&"players")
	if players.is_empty():
		return false
	for node: Node in players:
		var p := node as PlayerSoldier
		if p != null and p.life_state == PlayerSoldier.LifeState.ALIVE:
			return false
	return true


func _finish_match(victory: bool, reason: StringName) -> void:
	is_match_over = true
	victory_result = victory
	end_reason = reason
	var snapshot: Array[Dictionary] = _score_manager.get_sorted_snapshot() if _score_manager != null else []
	_sync_match_ended_rpc.rpc(victory, reason, snapshot)


@rpc("authority", "call_local", "reliable")
func _sync_match_ended_rpc(victory: bool, reason: StringName, final_scoreboard: Array[Dictionary]) -> void:
	is_match_over = true
	victory_result = victory
	end_reason = reason
	match_ended.emit(victory, reason, final_scoreboard)
