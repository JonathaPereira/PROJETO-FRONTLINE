class_name BunkerWoods
extends Node3D
## Mapa florestal com duas alturas físicas e uma travessia subterrânea.

const MAP_ID: StringName = &"bunker_woods"
const SURFACE: float = 6.0
const EXTENT: float = 56.0
const TUNNEL_HALF_WIDTH: float = 4.0
const DESCENT_START: float = 8.0
const DESCENT_END: float = 22.0
const ASCENT_START: float = 34.0
const ASCENT_END: float = 48.0
const BUNKER_FOOTPRINT := Rect2(-9.5, -11.5, 19, 19.5)
const DEFENSE_ZONE := Rect2(-18, -20, 36, 27)
const CORE_POSITION := Vector3(-4, SURFACE, -1.5)
const PINE := "res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf"
const FERN := "res://assets/models/nature/fern_02/fern_02_1k.gltf"
const SHRUB := "res://assets/models/nature/shrub_02/shrub_02_1k.gltf"
const ROCK := "res://assets/models/nature/rock_07/rock_07_1k.gltf"
const TRUNK := "res://assets/models/nature/dead_tree_trunk/dead_tree_trunk_1k.gltf"
const LAMP := "res://assets/models/environment/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"

@onready var terrain: Node3D = $Terrain
@onready var bunker: Node3D = $Bunker_Tunnel/Bunker
@onready var tunnel: Node3D = $Bunker_Tunnel/Tunnel
@onready var roofs: Node3D = $Bunker_Tunnel/RoofVisuals
@onready var vegetation: Node3D = $Vegetation
@onready var lighting: Node3D = $Lighting
@onready var spawns: Node3D = $Spawns

var _surface_cutaway: MeshInstance3D
var _map: OutpostAlphaMap
var _rendered: bool
var _materials: Dictionary
var _previous_occlusion: bool


static func surface_height(x: float, z: float) -> float:
	var edge: float = smoothstep(10.0, 25.0, maxf(absf(x), -z - 12.0))
	var relief: float = sin(x * 0.121 + z * 0.054) * 1.02 + cos(z * 0.15 - x * 0.064) * 0.91
	return SURFACE + edge * relief


static func can_build_at(position: Vector3) -> bool:
	return position.y >= SURFACE - 0.7 and DEFENSE_ZONE.has_point(Vector2(position.x, position.z))


func compose(map: OutpostAlphaMap) -> void:
	_map = map
	_rendered = not DisplayServer.get_name().to_lower().contains("headless")
	set_process(_rendered)
	map.static_obstacle_rects.clear()
	map.elevated_decks.clear()
	map.skybridges.clear()
	map.drop_pod_landing_points.clear()
	map.explosive_barrel_spawn_points.clear()
	map.is_enclosed_map = false
	map.map_half_extent = EXTENT
	map.player_speed_multiplier = 1.0
	map.player_dash_cd_multiplier = 1.0
	map.enemy_speed_multiplier = 1.0
	map.core_spawn_position = CORE_POSITION
	map.player_spawn_points = _markers("Squad", [Vector2(-37,-26), Vector2(-39,-23), Vector2(34,23), Vector2(37,23)])
	map.enemy_spawn_points = _markers("Threat", [Vector2(-44,14), Vector2(43,-17), Vector2(1,-43), Vector2(11,47)])
	map.supply_drop_positions = _markers("Supply", [Vector2(-14,-13), Vector2(13,-7), Vector2(8,3), Vector2(-10,8)])
	map.turret_pad_positions = _markers("Defense", [
		Vector2(-13,-7), Vector2(-13,1), Vector2(-10,-16), Vector2(-3,-16), Vector2(4,-17),
		Vector2(12,-13), Vector2(13,-7), Vector2(13,1), Vector2(8,2), Vector2(4,5),
	])
	if _rendered:
		_materials = _make_materials()
		_previous_occlusion = get_viewport().use_occlusion_culling
		get_viewport().use_occlusion_culling = true
	_build_terrain()
	_build_bunker()
	_build_tunnel()
	_build_forest()
	if _rendered:
		_build_lights()
	map._spawn_common_pads_and_beacons(Color(0.57, 0.83, 0.59))


func _process(_delta: float) -> void:
	var world := _map.get_parent().get_parent() as MatchWorld
	var player: PlayerSoldier = world.get_local_player() if world != null else null
	if player == null:
		return
	var overhead: bool = not player.is_fps_mode()
	var p: Vector3 = player.global_position
	var underground: bool = absf(p.x) < 5.0 and p.z >= DESCENT_START and p.z <= ASCENT_END and p.y < SURFACE - 0.4
	roofs.visible = not overhead
	if _surface_cutaway != null:
		_surface_cutaway.visible = not (overhead and underground)


func _exit_tree() -> void:
	if _rendered:
		get_viewport().use_occlusion_culling = _previous_occlusion


func _markers(prefix: String, points: Array[Vector2]) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for point: Vector2 in points:
		var marker := Marker3D.new()
		marker.name = "%s_%02d" % [prefix, result.size()]
		marker.position = Vector3(point.x, surface_height(point.x, point.y), point.y)
		spawns.add_child(marker)
		result.append(marker.position)
	return result


func _build_terrain() -> void:
	var ground := SurfaceTool.new()
	var over_tunnel := SurfaceTool.new()
	for tool: SurfaceTool in [ground, over_tunnel]:
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: int in range(-56, 56, 2):
		for x: int in range(-56, 56, 2):
			var in_shaft: bool = x >= -4 and x < 4 and ((z >= 8 and z < 22) or (z >= 34 and z < 48))
			if in_shaft:
				continue
			var terrain_lid: bool = x >= -10 and x < 10 and z >= 22 and z < 34
			var tool: SurfaceTool = over_tunnel if terrain_lid else ground
			var a := Vector3(x, surface_height(x, z), z)
			var b := Vector3(x + 2, surface_height(x + 2, z), z)
			var c := Vector3(x + 2, surface_height(x + 2, z + 2), z + 2)
			var d := Vector3(x, surface_height(x, z + 2), z + 2)
			for vertex: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(vertex)
	_terrain_section(ground, "ForestSurface")
	_surface_cutaway = _terrain_section(over_tunnel, "TerrainOverTunnel")
	for side: float in [-1.0, 1.0]:
		_solid(terrain, "ForestBoundary", Vector3(55.4 * side, 9, 0), Vector3(1, 18, 112))
		_solid(terrain, "ForestBoundary", Vector3(0, 9, 55.4 * side), Vector3(112, 18, 1))


func _terrain_section(tool: SurfaceTool, section_name: String) -> MeshInstance3D:
	tool.generate_normals()
	tool.index()
	var surface: ArrayMesh = tool.commit()
	var body := StaticBody3D.new()
	body.name = section_name
	var hitbox := CollisionShape3D.new()
	hitbox.shape = surface.create_trimesh_shape()
	body.add_child(hitbox)
	terrain.add_child(body)
	if not _rendered:
		return null
	var visual := MeshInstance3D.new()
	visual.mesh = surface
	visual.material_override = _materials["forest"]
	body.add_child(visual)
	return visual


func _build_bunker() -> void:
	var wall: Material = _materials.get("moss")
	var interior: Material = _materials.get("interior")
	var steel: Material = _materials.get("steel")
	for side: float in [-1.0, 1.0]:
		var outer_wall: StaticBody3D = _solid(bunker, "BunkerSide", Vector3(side * 9.3, 8.15, -1.6),
			Vector3(1.25, 4.3, 19.1), wall, true)
		_occluder(outer_wall, Vector3(1.03, 4.05, 18.86))
		_solid(bunker, "EntranceWing", Vector3(side * 6.65, 8.15, -11.0), Vector3(5.95, 4.3, 1.12), wall, true)
		_solid(bunker, "RearWing", Vector3(side * 6.8, 8.15, 7.7), Vector3(5.6, 4.3, 0.86), wall, true)
		_solid(bunker, "EntranceJamb", Vector3(side * 3.47, 7.72, -11.53), Vector3(0.58, 3.44, 0.8), steel, true)
		_box(bunker, Vector3(side * 8.56, 6.27, -1.6), Vector3(0.17, 0.54, 17.7), steel)
	_solid(bunker, "EntranceLintel", Vector3(0, 9.8, -11.1), Vector3(7.4, 1.3, 1.5), wall)
	_solid(bunker, "RearLintel", Vector3(0, 10.0, 7.8), Vector3(8.0, 0.86, 1.0), wall)
	var roof: StaticBody3D = _solid(bunker, "BunkerRoof", Vector3(0, 10.55, -1.65), Vector3(20.4, 1.0, 20.1))
	roof.add_to_group(&"woods_nonwalkable_roof")
	_box(roofs, roof.position, Vector3(20.4, 1.0, 20.1), wall)
	_box(roofs, Vector3(0.07, 10.27, -11.92), Vector3(19.3, 0.33, 0.8), wall)
	var door := Node3D.new()
	door.name = "OpenBlastDoor"
	door.position = Vector3(-3.15, 6.0, -11.61)
	door.rotation.y = 1.33
	bunker.add_child(door)
	_solid(door, "BlastDoorPanel", Vector3(1.30, 1.58, 0), Vector3(2.68, 3.16, 0.27), steel)
	for y: float in [0.24, 1.45, 2.82]:
		_box(door, Vector3(1.32, y, -0.16), Vector3(2.49, 0.13, 0.17), interior)
	if not _rendered:
		return
	CircularLaboratoryBuilder._sign(bunker, "BUNKER  //  B-07", Vector3(0, 9.78, -11.89), PI)
	CircularLaboratoryBuilder._sign(bunker, "SAÍDA SUBTERRÂNEA", Vector3(0, 10.30, 7.15), PI)
	for x: float in [-7.6, 6.8]:
		var model := Node3D.new()
		model.position = Vector3(x, SURFACE, 5.6)
		bunker.add_child(model)
		AssetSwapHelper.attach_fitted_model(model, CircularLaboratoryBuilder.CABINET, Vector3(1.85, 1.12, 0.95), true)


func _build_tunnel() -> void:
	var wall: Material = _materials.get("interior")
	var steel: Material = _materials.get("steel")
	var descending := Vector3(0, SURFACE, DESCENT_START)
	var flat_begin := Vector3(0, 0, DESCENT_END)
	var flat_end := Vector3(0, 0, ASCENT_START)
	var exit := Vector3(0, SURFACE, ASCENT_END)
	var segments: Array[Vector3] = [descending, flat_begin, flat_end, exit]
	for i: int in range(3):
		var a: Vector3 = segments[i]
		var b: Vector3 = segments[i + 1]
		var middle: Vector3 = (a + b) * 0.5
		var length: float = a.distance_to(b)
		var pitch: float = atan2(a.y - b.y, b.z - a.z)
		var normal: Vector3 = Vector3.UP.rotated(Vector3.RIGHT, pitch)
		var floor_center: Vector3 = middle - normal * 0.22
		_solid(tunnel, "PassageFloor%d" % i, floor_center, Vector3(8.1, 0.44, length + 0.023),
			wall if i < 2 else null, false, pitch, OutpostAlphaMap.LAYER_WORLD_STATIC)
		for side: float in [-1.0, 1.0]:
			var side_pos: Vector3 = middle + Vector3(side * 4.05, 2.22, 0)
			var side_wall: StaticBody3D = _solid(tunnel, "PassageWall", side_pos,
				Vector3(0.52, 4.68, length + 0.42), wall, false, pitch)
			_occluder(side_wall, Vector3(0.35, 4.42, length))
			_box(tunnel, side_pos - Vector3(side * 0.29, 1.91, 0), Vector3(0.12, 0.27, length + 0.10), steel, pitch)
		if i != 2:
			var roof_at: Vector3 = middle + Vector3.UP * 4.51
			var roof_size := Vector3(8.58, 0.51, length + 0.94)
			var slab: StaticBody3D = _solid(tunnel, "PassageRoof%d" % i, roof_at, roof_size, null, false, pitch)
			slab.add_to_group(&"woods_nonwalkable_roof")
			_box(roofs, roof_at, roof_size, _materials.get("moss") if i == 0 else wall, pitch)
	if _rendered:
		# Os degraus assentam na rampa contínua que os jogadores e o NavMesh usam.
		const STEPS: int = 26
		var tread_depth: float = (ASCENT_END - ASCENT_START) / STEPS
		for i: int in range(STEPS):
			var y: float = SURFACE * float(i + 1) / STEPS
			var z: float = ASCENT_START + (i + 0.5) * tread_depth
			_box(tunnel, Vector3(0, y - 0.16, z), Vector3(7.59, 0.32, tread_depth + 0.008), wall)
			_box(tunnel, Vector3(0, y - 0.019, z - tread_depth * 0.43), Vector3(7.58, 0.034, 0.055), steel)
		for z: float in [10.7, 16.3, 22.0, 27.8, 33.7, 42.0]:
			var floor_y: float = SURFACE * (1.0 - clampf((z - DESCENT_START) / (DESCENT_END - DESCENT_START), 0.0, 1.0))
			if z > ASCENT_START:
				floor_y = SURFACE * (z - ASCENT_START) / (ASCENT_END - ASCENT_START)
			_box(tunnel, Vector3(-3.67, floor_y + 2.75, z), Vector3(0.28, 0.48, 0.86), steel)
			_box(tunnel, Vector3(-3.5, floor_y + 2.75, z), Vector3(0.065, 0.30, 0.62), _materials["lamp"])
			_warm_light(Vector3(-3.24, floor_y + 2.67, z), 1.65, 7.3)


func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40777
	var trees: Array[Dictionary] = []
	var rocks: Array[Dictionary] = []
	for point: Vector2 in [
		Vector2(-9,-16), Vector2(8,-17), Vector2(-11,-21), Vector2(10,-26), Vector2(-14,-10),
		Vector2(13,-11), Vector2(-17,4), Vector2(15,10), Vector2(-31,-24), Vector2(28,21),
	]:
		_add_tree(trees, point, rng.randf_range(9.0, 13.8), rng.randf_range(0.0, TAU))
	for i: int in 285:
		var point := Vector2(rng.randf_range(-53, 53), rng.randf_range(-53, 53))
		if not _allows_tree(point):
			continue
		if trees.any(func(tree: Dictionary) -> bool:
			return Vector2(tree["at"].x, tree["at"].z).distance_to(point) < 4.1):
			continue
		_add_tree(trees, point, rng.randf_range(8.0, 13.5), rng.randf_range(0.0, TAU))
	for i: int in 38:
		var point := Vector2(rng.randf_range(-52, 52), rng.randf_range(-52, 52))
		if not _allows_tree(point) or DEFENSE_ZONE.grow(3.0).has_point(point):
			continue
		_add_rock(rocks, point, rng.randf_range(1.45, 3.45), rng.randf_range(0.0, TAU))
	for point: Vector2 in [Vector2(-31,-19), Vector2(-32,-28), Vector2(29,23), Vector2(30,31),
		Vector2(-9,-12.5), Vector2(10,-12), Vector2(-6.7,46), Vector2(6.8,46)]:
		_add_rock(rocks, point, 3.2, rng.randf_range(0.0, TAU))
	if not _rendered:
		return
	_batch(PINE, trees, "Pines", 6.8, 105.0, true)
	_batch(ROCK, rocks, "Rocks", 3.4, 98.0, true)
	var ferns: Array[Dictionary] = []
	var shrubs: Array[Dictionary] = []
	for i: int in 2590:
		var point := Vector2(rng.randf_range(-55.2, 55.2), rng.randf_range(-55.2, 55.2))
		if absf(point.x) < (4.65 if point.y > 6.5 else 2.9) or BUNKER_FOOTPRINT.has_point(point):
			continue
		if absf(point.y + 15.0 - sin(point.x * 0.11) * 2.3) < 1.45:
			continue
		var sample := {"at": Vector3(point.x, surface_height(point.x, point.y) - 0.07, point.y),
			"height": rng.randf_range(0.33, 1.03), "yaw": rng.randf_range(0.0, TAU)}
		(ferns if i % 3 != 0 else shrubs).append(sample)
	for side: float in [-1.0, 1.0]:
		for z: int in range(-30, -12, 2):
			var x: float = side * rng.randf_range(3.15, 6.0)
			ferns.append({"at": Vector3(x, surface_height(x, z) - 0.07, z),
				"height": rng.randf_range(0.52, 1.0), "yaw": rng.randf_range(0.0, TAU)})
	_batch(FERN, ferns, "Ferns", 1.9, 49.0, false)
	_batch(SHRUB, shrubs, "Shrubs", 1.8, 58.0, false)
	var landmark := Node3D.new()
	landmark.position = Vector3(-7, SURFACE, -18)
	vegetation.add_child(landmark)
	AssetSwapHelper.attach_fitted_model(landmark, TRUNK, Vector3(5.6, 1.3, 2.4), true, 0.42)


func _allows_tree(point: Vector2) -> bool:
	if BUNKER_FOOTPRINT.grow(3.3).has_point(point) or absf(point.x) < 6.0:
		return false
	if absf(point.y + 15.0 - sin(point.x * 0.11) * 2.3) < 2.8:
		return false
	for spawn: Vector3 in _map.player_spawn_points + _map.enemy_spawn_points + _map.turret_pad_positions:
		if Vector2(spawn.x, spawn.z).distance_to(point) < 3.8:
			return false
	return true


func _add_tree(trees: Array[Dictionary], point: Vector2, height: float, yaw: float) -> void:
	var at := Vector3(point.x, surface_height(point.x, point.y) - 0.06, point.y)
	trees.append({"at": at, "height": height, "yaw": yaw})
	var trunk := CylinderShape3D.new()
	trunk.radius = height * 0.044
	trunk.height = height * 0.61
	var body := StaticBody3D.new()
	body.name = "PineTrunk"
	body.position = at + Vector3.UP * trunk.height * 0.5
	body.collision_layer = 2
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	shape.shape = trunk
	body.add_child(shape)
	vegetation.add_child(body)
	_map.static_obstacle_rects.append(Rect2(point - Vector2.ONE * trunk.radius, Vector2.ONE * (trunk.radius * 2.0)))


func _add_rock(rocks: Array[Dictionary], point: Vector2, size: float, yaw: float) -> void:
	var at := Vector3(point.x, surface_height(point.x, point.y) - 0.21, point.y)
	rocks.append({"at": at, "height": size * 0.76, "yaw": yaw})
	_solid(vegetation, "StoneCover", at + Vector3.UP * (size * 0.32),
		Vector3(size * 0.88, size * 0.68, size * 0.81), null, true)


func _batch(path: String, samples: Array[Dictionary], batch_name: String, max_width: float, distance: float, shadows: bool) -> void:
	var model: PackedScene = load(path) as PackedScene
	if model == null or samples.is_empty():
		return
	var source := model.instantiate() as Node3D
	var bounds: AABB = AssetSwapHelper.compute_combined_aabb(source)
	var parts: Array[Dictionary] = []
	_collect_parts(source, Transform3D.IDENTITY, parts)
	var tiles: Dictionary = {}
	for sample: Dictionary in samples:
		var at: Vector3 = sample["at"]
		var tile := Vector2i(floori(at.x / 16.0), floori(at.z / 16.0))
		var uniform_scale: float = float(sample["height"]) / maxf(bounds.size.y, 0.01)
		var width_scale: float = minf(uniform_scale, max_width / maxf(maxf(bounds.size.x, bounds.size.z), 0.01))
		var size := Vector3(width_scale, uniform_scale, width_scale)
		var basis := Basis(Vector3.UP, float(sample["yaw"])) * Basis.from_scale(size)
		var center := Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z)
		if not tiles.has(tile):
			tiles[tile] = []
		(tiles[tile] as Array).append(Transform3D(basis, at - basis * center))
	for tile: Vector2i in tiles:
		var transforms: Array = tiles[tile]
		for part: Dictionary in parts:
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = part["mesh"]
			multimesh.instance_count = transforms.size()
			for i: int in transforms.size():
				multimesh.set_instance_transform(i, transforms[i] * part["transform"])
			var batch := MultiMeshInstance3D.new()
			batch.name = batch_name
			batch.multimesh = multimesh
			batch.material_override = part["material"]
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			batch.visibility_range_end = distance
			batch.lod_bias = 0.68
			vegetation.add_child(batch, true)
	source.free()


func _collect_parts(node: Node3D, transform: Transform3D, parts: Array[Dictionary]) -> void:
	if node is MeshInstance3D and node.mesh != null:
		parts.append({"mesh": node.mesh, "material": node.material_override, "transform": transform})
	for child: Node in node.get_children():
		if child is Node3D:
			_collect_parts(child, transform * child.transform, parts)


func _build_lights() -> void:
	for at: Vector3 in [Vector3(-2.8, 9.12, -7.4), Vector3(-1.2, 9.03, 3.6)]:
		var lamp := Node3D.new()
		lamp.position = at
		lighting.add_child(lamp)
		AssetSwapHelper.attach_fitted_model(lamp, LAMP, Vector3(0.63, 1.10, 0.63), true)
		_warm_light(at - Vector3.UP * 0.12, 2.8, 12.0)
	for side: float in [-1.0, 1.0]:
		_box(bunker, Vector3(side * 2.72, 8.65, -11.56), Vector3(0.21, 0.23, 0.13), _materials["lamp"])


func _occluder(parent: Node3D, size: Vector3) -> void:
	if not _rendered:
		return
	var volume := BoxOccluder3D.new()
	volume.size = size
	var node := OccluderInstance3D.new()
	node.occluder = volume
	parent.add_child(node)


func _warm_light(at: Vector3, energy: float, distance: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = Color(1.0, 0.69, 0.40)
	light.light_energy = energy
	light.omni_range = distance
	light.omni_attenuation = 1.40
	light.shadow_enabled = is_equal_approx(at.z, 10.7)
	lighting.add_child(light)


func _make_materials() -> Dictionary:
	var forest := ShaderMaterial.new()
	forest.shader = OutpostAlphaMap.FOREST_TERRAIN_SHADER
	for pair: Array in [["leaves", "forest_leaves_02"], ["mud", "mud_forest"], ["moss", "mossy_rock"]]:
		var root: String = "res://assets/textures/pbr/%s/%s" % [pair[1], pair[1]]
		forest.set_shader_parameter(pair[0] + "_albedo", load(root + "_diff_1k.jpg"))
		forest.set_shader_parameter(pair[0] + "_normal", load(root + "_nor_gl_1k.jpg"))
		forest.set_shader_parameter(pair[0] + "_rough", load(root + "_rough_1k.jpg"))
	var moss := ShaderMaterial.new()
	moss.shader = preload("res://assets/shaders/woods_bunker_concrete.gdshader")
	moss.set_shader_parameter("concrete_tex", preload("res://assets/textures/pbr/brushed_concrete_03/brushed_concrete_03_diff_1k.jpg"))
	moss.set_shader_parameter("rough_tex", preload("res://assets/textures/pbr/brushed_concrete_03/brushed_concrete_03_rough_1k.jpg"))
	moss.set_shader_parameter("moss_tex", preload("res://assets/textures/pbr/mossy_rock/mossy_rock_diff_1k.jpg"))
	return {
		"forest": forest, "moss": moss,
		"interior": CircularLaboratoryBuilder._pbr("brushed_concrete_03", Color(0.66, 0.61, 0.55), 0.0, 0.82, 0.43),
		"steel": CircularLaboratoryBuilder._pbr("metal_plate_02", Color(0.53, 0.56, 0.47), 0.34, 0.65, 0.60),
		"lamp": IndustrialRigBuilder._make_emissive(Color(1.0, 0.75, 0.43), 2.7),
	}


func _solid(
	parent: Node3D, label: String, at: Vector3, size: Vector3, material: Material = null,
	footprint: bool = false, pitch: float = 0.0, layer: int = OutpostAlphaMap.LAYER_COVER
) -> StaticBody3D:
	var body: StaticBody3D = _map._add_fortress_collider(parent, label, at, size, layer, pitch)
	if footprint:
		_map.static_obstacle_rects.append(Rect2(Vector2(at.x - size.x * 0.5, at.z - size.z * 0.5), Vector2(size.x, size.z)))
	if material != null:
		_box(body, Vector3.ZERO, size, material)
	return body


func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material, pitch: float = 0.0) -> void:
	if material == null:
		return
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.rotation.x = pitch
	parent.add_child(instance)

