class_name EconomyManager
extends Node
## Gerenciador autoritativo de Economia Individual (DEC-003).
## Cada jogador possui carteira própria (peer_id -> sucatas) com log auditável no Host.

const ASSIST_SCRAP_RATIO: float = 0.40
const REPAIR_SCRAP_REWARD: int = 8

var wallets: Dictionary = {} # peer_id (int) -> int
var transaction_log: Array[Dictionary] = []


func init_player(peer_id: int, starting_amount: int) -> void:
	if not NetworkManager.is_host():
		return
	wallets[peer_id] = starting_amount
	_record_tx(peer_id, starting_amount, &"starting_balance")
	_sync_wallet_rpc.rpc(peer_id, starting_amount, starting_amount, &"starting_balance")


func remove_player(peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	wallets.erase(peer_id)


func get_balance(peer_id: int) -> int:
	return int(wallets.get(peer_id, 0))


func can_afford(peer_id: int, cost: int) -> bool:
	return get_balance(peer_id) >= cost


func try_spend(peer_id: int, cost: int, reason: StringName) -> bool:
	if not NetworkManager.is_host():
		return false
	if cost < 0 or not can_afford(peer_id, cost):
		return false
	var new_bal: int = get_balance(peer_id) - cost
	wallets[peer_id] = new_bal
	_record_tx(peer_id, -cost, reason)
	_sync_wallet_rpc.rpc(peer_id, new_bal, -cost, reason)
	return true


func award_scrap(peer_id: int, amount: int, reason: StringName, world_pos: Vector3 = Vector3.ZERO) -> void:
	if not NetworkManager.is_host() or amount <= 0 or not wallets.has(peer_id):
		return
	var final_amount: int = amount
	if reason in [&"enemy_kill", &"enemy_assist", &"wave_bonus"]:
		var match_world := get_tree().get_first_node_in_group(&"match_world")
		if match_world != null:
			var rogue := match_world.get_node_or_null("MatchSystems/RoguelikeManager") as RoguelikeManager
			if rogue != null:
				final_amount = maxi(1, roundi(rogue.get_player_stat(peer_id, &"player", &"scrap_gain_mult", float(amount))))

	var new_bal: int = get_balance(peer_id) + final_amount
	wallets[peer_id] = new_bal
	_record_tx(peer_id, final_amount, reason)
	_sync_wallet_rpc.rpc(peer_id, new_bal, final_amount, reason)
	if world_pos != Vector3.ZERO:
		var match_world := get_tree().get_first_node_in_group(&"match_world")
		if match_world != null and match_world.has_method("spawn_floating_text_server"):
			match_world.call("spawn_floating_text_server", world_pos, "+%d SUCATAS" % final_amount, Color(1.0, 0.88, 0.30))


func award_kill_and_assists(
	killer_peer_id: int,
	contributors: Dictionary,
	base_scrap: int,
	world_pos: Vector3
) -> void:
	if not NetworkManager.is_host():
		return
	if killer_peer_id > 0 and wallets.has(killer_peer_id):
		award_scrap(killer_peer_id, base_scrap, &"enemy_kill", world_pos)

	var assist_amount: int = maxi(1, roundi(float(base_scrap) * ASSIST_SCRAP_RATIO))
	for pid_variant: Variant in contributors.keys():
		var pid: int = int(pid_variant)
		if pid <= 0 or pid == killer_peer_id or not wallets.has(pid):
			continue
		if float(contributors[pid_variant]) > 0.0:
			award_scrap(pid, assist_amount, &"enemy_assist", Vector3.ZERO)


func award_wave_bonus_to_all(bonus: int) -> void:
	if not NetworkManager.is_host() or bonus <= 0:
		return
	for pid_variant: Variant in wallets.keys():
		var pid: int = int(pid_variant)
		award_scrap(pid, bonus, &"wave_bonus", Vector3.ZERO)


func sync_all_wallets_to_peer(target_peer_id: int) -> void:
	if not NetworkManager.is_host():
		return
	for pid_variant: Variant in wallets.keys():
		var pid: int = int(pid_variant)
		_sync_wallet_rpc.rpc_id(target_peer_id, pid, int(wallets[pid]), 0, &"sync")


func get_recent_transactions_for_peer(peer_id: int, limit: int = 5) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for i: int in range(transaction_log.size() - 1, -1, -1):
		var tx: Dictionary = transaction_log[i]
		if int(tx.get("peer_id", 0)) == peer_id:
			items.append(tx)
			if items.size() >= limit:
				break
	return items


func _record_tx(peer_id: int, delta: int, reason: StringName) -> void:
	transaction_log.append({
		"time": Time.get_ticks_msec() * 0.001,
		"peer_id": peer_id,
		"delta": delta,
		"reason": reason,
		"balance": get_balance(peer_id),
	})
	if transaction_log.size() > 160:
		transaction_log.pop_front()


@rpc("authority", "call_local", "reliable")
func _sync_wallet_rpc(peer_id: int, new_balance: int, delta: int, reason: StringName) -> void:
	wallets[peer_id] = new_balance
	if not NetworkManager.is_host() and delta != 0:
		_record_tx(peer_id, delta, reason)
	EventBus.wallet_updated.emit(peer_id, new_balance, delta, reason)
