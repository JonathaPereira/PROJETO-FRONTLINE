class_name CardData
extends Resource
## Contrato de dados para cartas roguelike e sinergias por tags.

enum CardCategory {
	WEAPON,
	TURRET,
	CHARACTER,
	TEAM,
	LEGENDARY,
}

enum Rarity {
	COMMON,
	UNCOMMON,
	RARE,
	EPIC,
	LEGENDARY,
}

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var description: String = ""
@export var category: CardCategory = CardCategory.WEAPON
@export var rarity: Rarity = Rarity.COMMON
@export var weapon_filter: int = -1 # -1 = universal; 0=Assalto, 1=Plasma, 2=Granadas, 3=Sniper
@export var synergy_tags: Array[StringName] = []
@export var required_tags: Array[StringName] = []
@export var modifiers: Array[StatModifierData] = []

@export_group("Balanceamento")
@export var max_stacks: int = 0
@export var drop_weight: float = 0.0
