class_name StatContainer
extends RefCounted
## Contêiner de modificadores e tags de sinergia por jogador (ou global de equipe),
## calculando atributos em ordem determinística: Flat -> Soma Percentual -> Multiplicadores.

const STAT_FACTOR_LIMITS := {
	&"weapon": {
		&"damage_mult": Vector2(0.7, 1.65),
		&"fire_rate_mult": Vector2(0.7, 1.45),
		&"reload_speed_mult": Vector2(0.7, 1.55),
		&"mag_size_mult": Vector2(1.0, 1.85),
		&"aoe_radius_mult": Vector2(1.0, 1.60),
		&"crit_mult": Vector2(1.0, 1.75),
		&"recoil_mult": Vector2(0.56, 1.4),
	},
	&"turret": {&"damage_mult": Vector2(0.7, 1.45), &"fire_rate_mult": Vector2(0.7, 1.35), &"overload_cd_mult": Vector2(0.52, 1.0), &"range_mult": Vector2(0.7, 1.50), &"max_hp_mult": Vector2(0.7, 1.70)},
	&"player": {&"dash_cd_mult": Vector2(0.55, 1.0), &"damage_taken_mult": Vector2(0.65, 1.5), &"move_speed_mult": Vector2(0.75, 1.27), &"scrap_gain_mult": Vector2(0.7, 1.35)},
	&"core": {&"max_shield_flat": Vector2(1.0, 1.45), &"shield_regen_mult": Vector2(1.0, 1.5)},
}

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
	if card == null or (card.max_stacks > 0 and get_card_stacks(card.id) >= card.max_stacks):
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

	var limits: Dictionary = STAT_FACTOR_LIMITS.get(domain, {})
	var multiplier: float = maxf(0.15, 1.0 + pct_bonus) * mult_factor
	if limits.has(stat_key):
		var bounds: Vector2 = limits[stat_key]
		multiplier = clampf(multiplier, bounds.x, bounds.y)
	if domain == &"weapon" and stat_key == &"pierce_count":
		flat_bonus = minf(flat_bonus, 2.0)
	return (base_value + flat_bonus) * multiplier
