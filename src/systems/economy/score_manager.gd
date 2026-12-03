class_name ScoreManager
extends Node
## Placar Individual autoritativo (Host calcula, replica e destaca o líder atual).

var _entries: Dictionary = {} # peer_id (int) -> Dictionary
var sorted_entries: Array[Dictionary] = []


func register_player(peer_id: int, player_name: String, color_idx: int) -> void:
	if not NetworkManager.is_host():
		return
	_entries[peer_id] = {
		"peer_id": peer_id,
		"name": player_name,
		"color_index": color_idx,
		"score": 0,
		"kills": 0,
		"assists": 0,
		"damage_dealt": 0.0,
		"defensive_contribution": 0,
		"structures_built": 0,
		"structures_repaired": 0,
	}
	_broadcast_scoreboard()


func unregister_player(peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	_entries.erase(peer_id)
	_broadcast_scoreboard()


func record_damage(peer_id: int, amount: float, source_type: StringName) -> void:
	if not NetworkManager.is_host() or not _entries.has(peer_id):
		return
	var entry: Dictionary = _entries[peer_id]
	entry["damage_dealt"] = float(entry["damage_dealt"]) + amount
	if source_type == &"turret":
		entry["defensive_contribution"] = int(entry["defensive_contribution"]) + roundi(amount * 0.5)
	entry["score"] = int(entry["score"]) + roundi(amount * 0.25)
	_broadcast_scoreboard()


func record_kill_and_assists(
	killer_peer_id: int,
	contributors: Dictionary,
	base_score: int,
	source_type: StringName
) -> void:
	if not NetworkManager.is_host():
		return
	if _entries.has(killer_peer_id):
		var k_entry: Dictionary = _entries[killer_peer_id]
		k_entry["kills"] = int(k_entry["kills"]) + 1
		k_entry["score"] = int(k_entry["score"]) + base_score
		if source_type == &"turret":
			k_entry["defensive_contribution"] = int(k_entry["defensive_contribution"]) + roundi(base_score * 0.5)

	var assist_score: int = maxi(10, roundi(float(base_score) * 0.4))
	for pid_variant: Variant in contributors.keys():
		var pid: int = int(pid_variant)
		if pid == killer_peer_id or not _entries.has(pid):
			continue
		if float(contributors[pid_variant]) > 0.0:
			var a_entry: Dictionary = _entries[pid]
			a_entry["assists"] = int(a_entry["assists"]) + 1
			a_entry["score"] = int(a_entry["score"]) + assist_score

	_broadcast_scoreboard()


func record_structure_built(peer_id: int) -> void:
	if not NetworkManager.is_host() or not _entries.has(peer_id):
		return
	var entry: Dictionary = _entries[peer_id]
	entry["structures_built"] = int(entry["structures_built"]) + 1
	entry["defensive_contribution"] = int(entry["defensive_contribution"]) + 40
	entry["score"] = int(entry["score"]) + 40
	_broadcast_scoreboard()


func record_repair(peer_id: int, repaired_hp: float, increment_count: bool) -> void:
	if not NetworkManager.is_host() or not _entries.has(peer_id):
		return
	var entry: Dictionary = _entries[peer_id]
	var pts: int = maxi(1, roundi(repaired_hp * 0.6))
	entry["defensive_contribution"] = int(entry["defensive_contribution"]) + pts
	entry["score"] = int(entry["score"]) + pts
	if increment_count:
		entry["structures_repaired"] = int(entry["structures_repaired"]) + 1
	_broadcast_scoreboard()


func record_revive(peer_id: int) -> void:
	if not NetworkManager.is_host() or not _entries.has(peer_id):
		return
	var entry: Dictionary = _entries[peer_id]
	entry["defensive_contribution"] = int(entry["defensive_contribution"]) + 80
	entry["score"] = int(entry["score"]) + 80
	_broadcast_scoreboard()


func get_sorted_snapshot() -> Array[Dictionary]:
	return sorted_entries.duplicate(true)


func refresh_scoreboard() -> void:
	_broadcast_scoreboard()


func _broadcast_scoreboard() -> void:
	call_deferred("_broadcast_scoreboard_deferred")


func _broadcast_scoreboard_deferred() -> void:
	if not is_inside_tree() or not NetworkManager.is_host():
		return
	var match_world := get_tree().get_first_node_in_group(&"match_world")
	var rogue: RoguelikeManager = match_world.get_node_or_null("MatchSystems/RoguelikeManager") as RoguelikeManager if match_world != null else null
	var list: Array[Dictionary] = []
	for pid_variant: Variant in _entries.keys():
		var pid: int = int(pid_variant)
		var copy: Dictionary = (_entries[pid_variant] as Dictionary).duplicate(true)
		var card_names: Array[String] = []
		if rogue != null:
			for cid: StringName in rogue.get_player_cards(pid):
				var c_data: CardData = rogue.get_card_data(cid)
				card_names.append(c_data.display_name if c_data != null else String(cid))
		copy["cards"] = card_names
		list.append(copy)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: int = int(a["score"])
		var sb: int = int(b["score"])
		if sa == sb:
			return int(a["peer_id"]) < int(b["peer_id"])
		return sa > sb
	)
	_sync_scoreboard_rpc.rpc_id(1, list)
	if NetworkManager.is_network_session_active:
		for pid_v: Variant in NetworkManager.connected_peers.keys():
			var pid: int = int(pid_v)
			if pid != 1 and NetworkManager.is_peer_ready(pid):
				_sync_scoreboard_rpc.rpc_id(pid, list)


@rpc("authority", "call_local", "reliable")
func _sync_scoreboard_rpc(entries: Array[Dictionary]) -> void:
	sorted_entries = entries
	EventBus.scoreboard_updated.emit(sorted_entries)
