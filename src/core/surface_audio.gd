class_name SurfaceAudio
extends RefCounted
## Seleção local de sons a partir dos colisores já presentes no cenário.

const GROUND_MASK: int = 1 | 2 | 16
const FOOTSTEPS: Array[StringName] = [&"concrete", &"metal", &"grate", &"rock", &"dirt", &"water", &"wood"]
const IMPACTS: Array[StringName] = [&"concrete", &"metal", &"rock", &"dirt", &"water", &"wood", &"shield", &"chitin"]
const COLORS := {
	&"concrete": Color(0.90, 0.82, 0.68),
	&"metal": Color(1.0, 0.75, 0.36),
	&"rock": Color(0.78, 0.70, 0.63),
	&"dirt": Color(0.73, 0.49, 0.29),
	&"water": Color(0.58, 0.82, 0.97),
	&"wood": Color(0.72, 0.55, 0.31),
	&"shield": Color(0.45, 0.87, 1.0),
	&"chitin": Color(0.94, 0.46, 0.35),
}


static func raycast_ground(space: PhysicsDirectSpaceState3D, start: Vector3, finish: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(start, finish, GROUND_MASK)
	return space.intersect_ray(query)


static func material_at(collider: Node, position: Vector3) -> StringName:
	if (collider is Area3D and collider.get_parent() is EnemyBase) or collider is EnemyBase or collider is PlayerSoldier:
		return &"chitin"
	if collider is CoreMachine:
		return &"shield" if collider.shield > 0.0 else &"metal"
	if collider is DefenseStructure:
		return &"metal"
	if collider == null:
		return &"concrete"
	var parent_labels := PackedStringArray()
	var arena: OutpostAlphaMap
	var parent: Node = collider.get_parent()
	while parent != null:
		if parent is OutpostAlphaMap:
			arena = parent
			break
		parent_labels.append(String(parent.name))
		parent = parent.get_parent()
	var in_water: bool = false
	if arena != null and collider.name == &"Ground":
		for zone: HazardZone in arena.hazard_zones:
			if zone.hazard_type == HazardZone.HazardType.SHALLOW_WATER and zone.contains_world_point(position):
				in_water = true
				break
	var biome: StringName = arena.layout_variant if arena != null else &"outpost_alpha"
	return classify(String(collider.name), " ".join(parent_labels), biome, in_water)


static func classify(body_label: String, ancestry: String, biome: StringName, in_water: bool) -> StringName:
	if body_label == "Ground":
		if in_water:
			return &"water"
		match biome:
			&"coastal_rig":
				return &"metal"
			&"dense_forest", &"canyon_depot":
				return &"dirt"
			&"lava_caldera":
				return &"rock"
		return &"concrete"
	var label: String = body_label.to_lower()
	var parents: String = ancestry.to_lower()
	if label.contains("trunk") or label.contains("crate") or label == "cargocover":
		return &"wood"
	if label.contains("rock") or label.contains("basalt") or label.contains("boulder") or label.contains("grove"):
		return &"rock"
	if parents.contains("skybridge") or parents.contains("channelbridge") or label.contains("catwalk"):
		return &"grate" if not label.contains("pier") else &"concrete"
	if label.begins_with("cargo") or label.contains("container") or label.contains("rail") or label.contains("fuel"):
		return &"metal"
	if label in ["deckslab", "rampslope"] or label.contains("platform"):
		return &"metal"
	return &"concrete"


static func footstep_id(material: StringName, variant: int) -> StringName:
	return StringName("step_%s_%d" % [material if FOOTSTEPS.has(material) else &"concrete", posmod(variant, 3)])


static func impact_id(material: StringName) -> StringName:
	return StringName("impact_%s" % (&"metal" if material == &"grate" else material if IMPACTS.has(material) else &"concrete"))


static func step_spacing(sprinting: bool, crouching: bool) -> float:
	return 1.55 if sprinting else (1.22 if crouching else 1.82)
