class_name StatContainer
extends RefCounted
## Contêiner de modificadores e tags de sinergia por jogador (ou global de equipe),
## calculando atributos em ordem determinística: Flat -> Soma Percentual -> Multiplicadores.

var active_tags: Dictionary = {} # StringName -> bool
var card_stacks: Dictionary = {} # StringName -> int
var acquired_card_ids: Array[StringName] = []
var _modifiers: Array[StatModifierData] = []


func clear() -> void:
	active_tags.clear()
	card_stacks.clear()
	acquired_card_ids.clear()
	_modifiers.clear()


func has_tag(tag: StringName) -> bool:
	return bool(active_tags.get(tag, false))


func has_all_tags(tags: Array[StringName]) -> bool:
	for t: StringName in tags:
		if not has_tag(t):
			return false
	return true


func get_card_stacks(card_id: StringName) -> int:
	return int(card_stacks.get(card_id, 0))


func apply_card(card: CardData) -> void:
	if card == null:
		return
	card_stacks[card.id] = get_card_stacks(card.id) + 1
	acquired_card_ids.append(card.id)
	for tag: StringName in card.synergy_tags:
		active_tags[tag] = true
	for mod: StatModifierData in card.modifiers:
		if mod == null:
			continue
		_modifiers.append(mod)
		for granted: StringName in mod.granted_tags:
			active_tags[granted] = true


func compute(domain: StringName, stat_key: StringName, base_value: float) -> float:
	var flat_bonus: float = 0.0
	var pct_bonus: float = 0.0
	var mult_factor: float = 1.0

	for mod: StatModifierData in _modifiers:
		if mod.target_domain != domain or mod.stat_key != stat_key:
			continue
		if not mod.required_tags.is_empty() and not has_all_tags(mod.required_tags):
			continue
		match mod.operation:
			StatModifierData.Operation.ADD_FLAT:
				flat_bonus += mod.value
			StatModifierData.Operation.ADD_PERCENT:
				pct_bonus += mod.value
			StatModifierData.Operation.MULTIPLY:
				mult_factor *= mod.value

	var value: float = (base_value + flat_bonus) * maxf(0.15, 1.0 + pct_bonus) * mult_factor
	return value
