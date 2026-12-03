class_name RoguelikeManager
extends Node
## Gerenciador autoritativo do deck roguelike (16 cartas), sorteio ponderado 1-de-3 simultâneo
## por jogador (DEC-007), validação por RPC e cálculo de sinergias via StatContainer.

const CARD_PATHS: Array[String] = [
	"res://src/data/resources/cards/card_incendiary_rounds.tres",
	"res://src/data/resources/cards/card_piercing_bolts.tres",
	"res://src/data/resources/cards/card_conductive_ammo.tres",
	"res://src/data/resources/cards/card_fast_mag.tres",
	"res://src/data/resources/cards/card_volatile_kills.tres",
	"res://src/data/resources/cards/card_turret_range.tres",
	"res://src/data/resources/cards/card_turret_overdrive.tres",
	"res://src/data/resources/cards/card_turret_armor.tres",
	"res://src/data/resources/cards/card_tesla_turrets.tres",
	"res://src/data/resources/cards/card_servo_boots.tres",
	"res://src/data/resources/cards/card_field_engineer.tres",
	"res://src/data/resources/cards/card_heavy_plating.tres",
	"res://src/data/resources/cards/card_core_capacitor.tres",
	"res://src/data/resources/cards/card_scrap_scavenger.tres",
	"res://src/data/resources/cards/card_legendary_arc_overload.tres",
	"res://src/data/resources/cards/card_legendary_thermal_shock.tres",
	"res://src/data/resources/cards/card_cryo_rounds.tres",
	"res://src/data/resources/cards/card_rapid_barrel.tres",
	"res://src/data/resources/cards/card_precision_optics.tres",
	"res://src/data/resources/cards/card_turret_cryo_core.tres",
	"res://src/data/resources/cards/card_turret_overload_cell.tres",
	"res://src/data/resources/cards/card_adrenaline_dash.tres",
	"res://src/data/resources/cards/card_bastion_protocol.tres",
	"res://src/data/resources/cards/card_legendary_cryo_nova.tres",
]

var card_catalog: Dictionary = {} # StringName -> CardData
var player_stats: Dictionary = {} # peer_id -> StatContainer
var team_stats: StatContainer = StatContainer.new()
var pending_offers: Dictionary = {} # peer_id -> Array[StringName]
var last_rejected_reason: String = ""

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_load_catalog()


func _load_catalog() -> void:
	card_catalog.clear()
	for path: String in CARD_PATHS:
		var card: CardData = load(path) as CardData
		if card != null and card.id != &"":
			card_catalog[card.id] = card


func ensure_player_container(peer_id: int) -> StatContainer:
	if not player_stats.has(peer_id):
		player_stats[peer_id] = StatContainer.new()
	return player_stats[peer_id] as StatContainer


func get_player_stat(peer_id: int, domain: StringName, stat_key: StringName, base_value: float) -> float:
	if not player_stats.has(peer_id):
		return base_value
	return (player_stats[peer_id] as StatContainer).compute(domain, stat_key, base_value)


func get_team_stat(domain: StringName, stat_key: StringName, base_value: float) -> float:
	return team_stats.compute(domain, stat_key, base_value)


func player_has_tag(peer_id: int, tag: StringName) -> bool:
	if not player_stats.has(peer_id):
		return false
	return (player_stats[peer_id] as StatContainer).has_tag(tag)


func get_player_cards(peer_id: int) -> Array[StringName]:
	if not player_stats.has(peer_id):
		return []
	return (player_stats[peer_id] as StatContainer).acquired_card_ids.duplicate()


func get_card_data(card_id: StringName) -> CardData:
	return card_catalog.get(card_id, null) as CardData


func get_pending_offer(peer_id: int) -> Array[StringName]:
	var result: Array[StringName] = []
	if pending_offers.has(peer_id):
		for cid: StringName in pending_offers[peer_id]:
			result.append(cid)
	return result


func has_any_pending_offer() -> bool:
	return not pending_offers.is_empty()


func offer_cards_for_wave(peer_ids: Array[int], _wave_index: int) -> void:
	if not NetworkManager.is_host():
		return
	for pid: int in peer_ids:
		var stats: StatContainer = ensure_player_container(pid)
		var choices: Array[StringName] = _roll_three_cards_for_player(stats)
		if choices.is_empty():
			continue
		pending_offers[pid] = choices
		var serialized: Array[String] = []
		for cid: StringName in choices:
			serialized.append(String(cid))
		_sync_card_offer_rpc.rpc(pid, serialized)


@rpc("any_peer", "call_local", "reliable")
func request_pick_card(card_id_str: String) -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	apply_card_pick_for_peer(sender_id, StringName(card_id_str))


func apply_card_pick_for_peer(peer_id: int, card_id: StringName) -> bool:
	if not NetworkManager.is_host():
		return false
	if not pending_offers.has(peer_id):
		last_rejected_reason = "Nenhuma oferta pendente para peer %d." % peer_id
		return false
	var offered: Array = pending_offers[peer_id]
	if not offered.has(card_id):
		last_rejected_reason = "Carta %s não está na oferta do peer %d." % [String(card_id), peer_id]
		return false

	var card: CardData = get_card_data(card_id)
	if card == null:
		last_rejected_reason = "Carta %s inválida." % String(card_id)
		return false

	pending_offers.erase(peer_id)
	var container: StatContainer = ensure_player_container(peer_id)
	container.apply_card(card)
	if card.category == CardData.CardCategory.TEAM:
		team_stats.apply_card(card)

	var all_cards: Array[String] = []
	for cid: StringName in container.acquired_card_ids:
		all_cards.append(String(cid))

	_sync_card_picked_rpc.rpc(peer_id, String(card_id), all_cards)
	return true


func _roll_three_cards_for_player(stats: StatContainer) -> Array[StringName]:
	var pool: Array[CardData] = []
	var weights: Array[float] = []
	for card: CardData in card_catalog.values():
		if card == null:
			continue
		var stacks: int = stats.get_card_stacks(card.id)
		if card.max_stacks > 0 and stacks >= card.max_stacks:
			continue
		if not card.required_tags.is_empty() and not stats.has_all_tags(card.required_tags):
			continue
		var w: float = maxf(0.1, card.drop_weight)
		# Sinergia aumenta chance de cartas compatíveis aparecerem
		for stag: StringName in card.synergy_tags:
			if stats.has_tag(stag):
				w *= 1.65
		pool.append(card)
		weights.append(w)

	var picked: Array[StringName] = []
	for _slot: int in range(mini(3, pool.size())):
		var total_w: float = 0.0
		for w: float in weights:
			total_w += w
		if total_w <= 0.001:
			break
		var roll: float = _rng.randf_range(0.0, total_w)
		var acc: float = 0.0
		var chosen_idx: int = 0
		for i: int in range(pool.size()):
			acc += weights[i]
			if roll <= acc:
				chosen_idx = i
				break
		picked.append(pool[chosen_idx].id)
		pool.remove_at(chosen_idx)
		weights.remove_at(chosen_idx)

	return picked


@rpc("authority", "call_local", "reliable")
func _sync_card_offer_rpc(peer_id: int, serialized_ids: Array[String]) -> void:
	var ids: Array[StringName] = []
	for s: String in serialized_ids:
		ids.append(StringName(s))
	pending_offers[peer_id] = ids
	EventBus.cards_offered.emit(peer_id, ids)


@rpc("authority", "call_local", "reliable")
func _sync_card_picked_rpc(peer_id: int, card_id_str: String, all_card_strs: Array[String]) -> void:
	pending_offers.erase(peer_id)
	if not NetworkManager.is_host():
		var container: StatContainer = ensure_player_container(peer_id)
		container.clear()
		for s: String in all_card_strs:
			var c: CardData = get_card_data(StringName(s))
			if c != null:
				container.apply_card(c)
				if c.category == CardData.CardCategory.TEAM:
					# Equipe é sincronizada diretamente no host; apenas mantemos contagem local para UI
					pass
	EventBus.card_selected.emit(peer_id, StringName(card_id_str))
