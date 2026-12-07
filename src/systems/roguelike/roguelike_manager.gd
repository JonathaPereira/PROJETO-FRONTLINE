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
	"res://src/data/resources/cards/card_assault_drum_mag.tres",
	"res://src/data/resources/cards/card_assault_hollow_point.tres",
	"res://src/data/resources/cards/card_assault_thermite_mag.tres",
	"res://src/data/resources/cards/card_plasma_battery_pack.tres",
	"res://src/data/resources/cards/card_plasma_arc_coil.tres",
	"res://src/data/resources/cards/card_plasma_cryo_condenser.tres",
	"res://src/data/resources/cards/card_grenade_bandolier.tres",
	"res://src/data/resources/cards/card_grenade_shrapnel_core.tres",
	"res://src/data/resources/cards/card_grenade_napalm_shell.tres",
	"res://src/data/resources/cards/card_sniper_match_mag.tres",
	"res://src/data/resources/cards/card_sniper_sabot_penetrator.tres",
	"res://src/data/resources/cards/card_sniper_rail_overcharge.tres",
]

const REROLL_BASE_COST: int = 35
const REROLL_STEP_COST: int = 20

var card_catalog: Dictionary = {} # StringName -> CardData
var player_stats: Dictionary = {} # peer_id -> StatContainer
var team_stats: StatContainer = StatContainer.new()
var pending_offers: Dictionary = {} # peer_id -> Array[StringName]
var pending_weapon_drafts: Dictionary = {} # peer_id -> Array[Dictionary]
var offer_reroll_counts: Dictionary = {} # peer_id -> int
var last_rejected_reason: String = ""
var _field_bonus_active: Dictionary = {}
var _deferred_offer_count: Dictionary = {}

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
	return not pending_offers.is_empty() or not pending_weapon_drafts.is_empty()


func get_pending_weapon_draft(peer_id: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if pending_weapon_drafts.has(peer_id):
		for opt: Variant in pending_weapon_drafts[peer_id]:
			if opt is Dictionary:
				result.append(opt as Dictionary)
	return result


func offer_elemental_weapon_draft(peer_ids: Array[int], milestone_wave: int) -> void:
	if not NetworkManager.is_host():
		return
	var weapon_names: Array[String] = [
		"Fuzil de Assalto M41",
		"Rifle de Plasma VX-9",
		"Lança-Granadas M79",
		"Rifle Sniper Railgun",
	]
	var elem_info: Dictionary = {
		PlayerSoldier.WEAPON_ELEM_BURN: {"name": "INCENDIÁRIO", "tag": "FOGO", "desc": "Tiros aplicam Queimadura (14 DPS por 3.5s) e ativam sinergia térmica."},
		PlayerSoldier.WEAPON_ELEM_SHOCK: {"name": "VOLTAICO", "tag": "CHOQUE", "desc": "Tiros aplicam Choque (+15% vulnerabilidade e lentidão tática)."},
		PlayerSoldier.WEAPON_ELEM_CRYO: {"name": "CRIOGÊNICO", "tag": "CRIO", "desc": "Tiros aplicam Crio (-45% velocidade e fragilização para torretas)."},
	}
	for pid: int in peer_ids:
		var unlocked_mask: int = _get_player_unlocked_mask(pid)
		var unowned: Array[int] = []
		var owned: Array[int] = []
		for w_i: int in range(4):
			if (unlocked_mask & (1 << w_i)) == 0:
				unowned.append(w_i)
			else:
				owned.append(w_i)
		unowned.shuffle()
		owned.shuffle()
		var candidate_weapons: Array[int] = []
		for w_i: int in unowned:
			if candidate_weapons.size() < 3:
				candidate_weapons.append(w_i)
		for w_i: int in owned:
			if candidate_weapons.size() < 3:
				candidate_weapons.append(w_i)

		var elems: Array[int] = [
			PlayerSoldier.WEAPON_ELEM_BURN,
			PlayerSoldier.WEAPON_ELEM_SHOCK,
			PlayerSoldier.WEAPON_ELEM_CRYO,
		]
		elems.shuffle()

		var options: Array[Dictionary] = []
		for idx: int in range(mini(3, candidate_weapons.size())):
			var w_idx: int = candidate_weapons[idx]
			var e_mode: int = elems[idx % elems.size()]
			var einfo: Dictionary = elem_info[e_mode]
			options.append({
				"weapon_idx": w_idx,
				"element_mode": e_mode,
				"milestone_wave": milestone_wave,
				"title": "%s • %s" % [weapon_names[w_idx], str(einfo["name"])],
				"element_tag": str(einfo["tag"]),
				"summary": str(einfo["desc"]),
			})
		pending_weapon_drafts[pid] = options
		_sync_weapon_draft_rpc.rpc(pid, options)


@rpc("any_peer", "call_local", "reliable")
func request_pick_weapon_draft(choice_idx: int) -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	apply_weapon_draft_for_peer(sender_id, choice_idx)


func apply_weapon_draft_for_peer(peer_id: int, choice_idx: int) -> bool:
	if not NetworkManager.is_host():
		return false
	if not pending_weapon_drafts.has(peer_id):
		return false
	var options: Array = pending_weapon_drafts[peer_id]
	if choice_idx < 0 or choice_idx >= options.size():
		return false
	var picked: Dictionary = options[choice_idx] as Dictionary
	var w_idx: int = int(picked.get("weapon_idx", 0))
	var e_mode: int = int(picked.get("element_mode", PlayerSoldier.WEAPON_ELEM_BURN))
	pending_weapon_drafts.erase(peer_id)

	var mw := get_tree().get_first_node_in_group(&"match_world")
	if mw != null and mw.get("players_container") != null:
		var p := mw.players_container.get_node_or_null("Player_%d" % peer_id) as PlayerSoldier
		if p != null:
			p.grant_elemental_weapon_server(w_idx, e_mode)
	_sync_weapon_draft_picked_rpc.rpc(peer_id, w_idx, e_mode)
	return true


@rpc("authority", "call_local", "reliable")
func _sync_weapon_draft_rpc(peer_id: int, options: Array) -> void:
	pending_weapon_drafts[peer_id] = options.duplicate(true)
	EventBus.weapon_draft_offered.emit(peer_id, options)


@rpc("authority", "call_local", "reliable")
func _sync_weapon_draft_picked_rpc(peer_id: int, weapon_idx: int, element_mode: int) -> void:
	pending_weapon_drafts.erase(peer_id)
	EventBus.weapon_draft_selected.emit(peer_id, weapon_idx, element_mode)


func offer_cards_for_wave(peer_ids: Array[int], _wave_index: int) -> void:
	if not NetworkManager.is_host():
		return
	for pid: int in peer_ids:
		if _field_bonus_active.has(pid):
			_deferred_offer_count[pid] = int(_deferred_offer_count.get(pid, 0)) + 1
		else:
			_offer_cards_to_peer(pid)


func offer_field_bonus(peer_ids: Array[int], wave_index: int) -> void:
	if not NetworkManager.is_host():
		return
	for pid: int in peer_ids:
		if pending_offers.has(pid):
			_deferred_offer_count[pid] = int(_deferred_offer_count.get(pid, 0)) + 1
			continue
		offer_cards_for_wave([pid], wave_index)
		if pending_offers.has(pid):
			_field_bonus_active[pid] = true


func discard_peer_offers(peer_id: int) -> void:
	pending_offers.erase(peer_id)
	pending_weapon_drafts.erase(peer_id)
	offer_reroll_counts.erase(peer_id)
	_field_bonus_active.erase(peer_id)
	_deferred_offer_count.erase(peer_id)


func get_reroll_cost(peer_id: int) -> int:
	return REROLL_BASE_COST + int(offer_reroll_counts.get(peer_id, 0)) * REROLL_STEP_COST


func _get_player_unlocked_mask(peer_id: int) -> int:
	var tree: SceneTree = get_tree()
	if tree == null:
		return 15
	var mw := tree.get_first_node_in_group(&"match_world")
	if mw == null or mw.get("players_container") == null:
		return 15
	var p := mw.players_container.get_node_or_null("Player_%d" % peer_id) as PlayerSoldier
	if p == null:
		return 15
	return p.unlocked_weapon_mask


func _offer_cards_to_peer(peer_id: int) -> void:
	offer_reroll_counts[peer_id] = 0
	var unlocked_mask: int = _get_player_unlocked_mask(peer_id)
	var choices: Array[StringName] = _roll_three_cards_for_player(ensure_player_container(peer_id), unlocked_mask)
	if choices.is_empty():
		pending_offers.erase(peer_id)
		return
	pending_offers[peer_id] = choices
	var serialized: Array[String] = []
	for cid: StringName in choices:
		serialized.append(String(cid))
	_sync_card_offer_rpc.rpc(peer_id, serialized, 0)


func _card_available(card: CardData, stats: StatContainer, unlocked_mask: int = 15) -> bool:
	if card.weapon_filter >= 0 and (unlocked_mask & (1 << card.weapon_filter)) == 0:
		return false
	if not stats.has_all_tags(card.required_tags):
		return false
	if card.max_stacks <= 0:
		return true
	var stack_owner: StatContainer = team_stats if card.category == CardData.CardCategory.TEAM else stats
	return stack_owner.get_card_stacks(card.id) < card.max_stacks


@rpc("any_peer", "call_local", "reliable")
func request_reroll_offer() -> void:
	if not NetworkManager.is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id == 0:
		sender_id = multiplayer.get_unique_id()
	reroll_offer_for_peer(sender_id)


func reroll_offer_for_peer(peer_id: int) -> bool:
	if not NetworkManager.is_host():
		return false
	if not pending_offers.has(peer_id):
		last_rejected_reason = "Nenhuma oferta pendente para reroll."
		return false
	var cost: int = get_reroll_cost(peer_id)
	var mw := get_tree().get_first_node_in_group(&"match_world")
	if mw == null or mw.get("economy_manager") == null:
		return false
	var eco: EconomyManager = mw.economy_manager as EconomyManager
	if eco == null or not eco.try_spend(peer_id, cost, &"card_reroll"):
		last_rejected_reason = "Sucata insuficiente para reroll (%d)." % cost
		return false

	var prev_ids: Array[StringName] = get_pending_offer(peer_id)
	var next_count: int = int(offer_reroll_counts.get(peer_id, 0)) + 1
	offer_reroll_counts[peer_id] = next_count
	var unlocked_mask: int = _get_player_unlocked_mask(peer_id)
	var choices: Array[StringName] = _roll_three_cards_for_player(ensure_player_container(peer_id), unlocked_mask, prev_ids)
	if choices.is_empty():
		return false
	pending_offers[peer_id] = choices
	var serialized: Array[String] = []
	for cid: StringName in choices:
		serialized.append(String(cid))
	_sync_card_offer_rpc.rpc(peer_id, serialized, next_count)
	return true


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

	var container: StatContainer = ensure_player_container(peer_id)
	if not _card_available(card, container, _get_player_unlocked_mask(peer_id)):
		last_rejected_reason = "Limite de cópias alcançado."
		_offer_cards_to_peer(peer_id)
		if not pending_offers.has(peer_id):
			_field_bonus_active.erase(peer_id)
		return false
	pending_offers.erase(peer_id)
	offer_reroll_counts.erase(peer_id)
	container.apply_card(card)
	if card.category == CardData.CardCategory.TEAM:
		team_stats.apply_card(card)

	var all_cards: Array[String] = []
	for cid: StringName in container.acquired_card_ids:
		all_cards.append(String(cid))

	_sync_card_picked_rpc.rpc(peer_id, String(card_id), all_cards)
	_field_bonus_active.erase(peer_id)
	var deferred: int = int(_deferred_offer_count.get(peer_id, 0))
	if deferred > 0:
		_deferred_offer_count.erase(peer_id)
		if deferred > 1:
			_deferred_offer_count[peer_id] = deferred - 1
		offer_field_bonus([peer_id], 0)
	return true


func _roll_three_cards_for_player(
	stats: StatContainer,
	unlocked_mask: int = 15,
	exclude_ids: Array[StringName] = []
) -> Array[StringName]:
	var pool: Array[CardData] = []
	var weights: Array[float] = []
	var fallback_pool: Array[CardData] = []
	var fallback_weights: Array[float] = []
	for card: CardData in card_catalog.values():
		if card == null:
			continue
		if not _card_available(card, stats, unlocked_mask):
			continue
		var w: float = maxf(0.1, card.drop_weight)
		# Cartas específicas da arma equipada ganham prioridade de build
		if card.weapon_filter >= 0:
			w *= 1.65
		# Sinergia aumenta chance de cartas compatíveis aparecerem
		for stag: StringName in card.synergy_tags:
			if stats.has_tag(stag):
				w *= 1.25
				break
		fallback_pool.append(card)
		fallback_weights.append(w)
		if not exclude_ids.has(card.id):
			pool.append(card)
			weights.append(w)
	if pool.size() < 3:
		pool = fallback_pool
		weights = fallback_weights

	var picked: Array[StringName] = []
	var picked_categories: Dictionary = {}
	for _slot: int in range(mini(3, pool.size())):
		var total_w: float = 0.0
		var slot_weights: Array[float] = []
		for i: int in range(pool.size()):
			var cat: int = pool[i].category
			# Diversifica ofertas entre Arma, Torre e Soldado (Durabilidade/Velocidade) (SP17)
			var diversity_mult: float = 0.50 if picked_categories.has(cat) else 1.15
			var eff_w: float = weights[i] * diversity_mult
			slot_weights.append(eff_w)
			total_w += eff_w
		if total_w <= 0.001:
			break
		var roll: float = _rng.randf_range(0.0, total_w)
		var acc: float = 0.0
		var chosen_idx: int = 0
		for i: int in range(pool.size()):
			acc += slot_weights[i]
			if roll <= acc:
				chosen_idx = i
				break
		picked_categories[pool[chosen_idx].category] = true
		picked.append(pool[chosen_idx].id)
		pool.remove_at(chosen_idx)
		weights.remove_at(chosen_idx)

	return picked


@rpc("authority", "call_local", "reliable")
func _sync_card_offer_rpc(peer_id: int, serialized_ids: Array[String], reroll_count: int = 0) -> void:
	var ids: Array[StringName] = []
	for s: String in serialized_ids:
		ids.append(StringName(s))
	pending_offers[peer_id] = ids
	offer_reroll_counts[peer_id] = reroll_count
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
