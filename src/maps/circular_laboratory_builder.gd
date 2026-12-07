class_name CircularLaboratoryBuilder
extends RefCounted

const MAP_ID: StringName = &"circular_laboratory"
const RADIUS: float = 64.0
const CEILING: float = 7.8
const SECTOR_RADIUS: float = 43.0
const SECTOR_SIZE := Vector2(18.0, 14.2)
const WORKSHOP_HDRI: String = "res://assets/textures/hdri/industrial_workshop_foundry_1k.hdr"
const BARREL: String = "res://assets/models/environment/barrel_01/Barrel_01_1k.gltf"
const PANEL_MODEL: String = "res://assets/models/environment/power_box_01/power_box_01_1k.gltf"
const TOOLBOX_MODEL: String = "res://assets/models/environment/metal_toolbox/metal_toolbox_1k.gltf"
const PIPES: String = "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"
const GENERATOR: String = "res://assets/models/environment/portable_generator/portable_generator_1k.gltf"
const CABINET: String = "res://assets/models/environment/utility_box_02/utility_box_02_1k.gltf"
const BARRIER: String = "res://assets/models/environment/concrete_road_barrier_02/concrete_road_barrier_02_1k.gltf"
const SECTORS: Array[String] = ["01  ANÁLISE", "02  ENERGIA", "03  OFICINA", "04  PRESSURIZAÇÃO"]


static func build(map: OutpostAlphaMap) -> void:
	map.static_obstacle_rects.clear()
	map.elevated_decks.clear()
	map.skybridges.clear()
	map.is_enclosed_map = true
	map.drop_pod_landing_points.clear()
	map.explosive_barrel_spawn_points.clear()
	map.map_half_extent = RADIUS
	map.player_speed_multiplier = 1.0
	map.player_dash_cd_multiplier = 1.0
	map.enemy_speed_multiplier = 1.0
	map.core_spawn_position = Vector3.ZERO
	map.enemy_spawn_points = []
	map.turret_pad_positions = []
	map.supply_drop_positions = []
	map.player_spawn_points = [Vector3(-5, 0, -5), Vector3(5, 0, -5), Vector3(-5, 0, 5), Vector3(5, 0, 5)]
	var rendered: bool = not DisplayServer.get_name().to_lower().contains("headless")
	var mats: Dictionary = _materials() if rendered else {}
	var roof := Node3D.new()
	roof.name = "LaboratoryCutaway"
	map.geometry_root.add_child(roof)
	map.interior_roof_root = roof

	_slab(map.geometry_root, "CircularSlab", RADIUS + 0.4, 0.6, -0.3)
	_slab(map.geometry_root, "CeilingCollision", RADIUS + 0.4, 0.34, CEILING + 0.17)
	if rendered:
		_disc(map.geometry_root, RADIUS + 0.4, 0.60, -0.30, mats["floor"])
		_disc(roof, RADIUS + 0.4, 0.34, CEILING + 0.17, mats["steel"])
		_disc(map.geometry_root, 14.2, 0.04, 0.004, mats["deck"])
		_ring(map.geometry_root, 33.8, 3.2, 0.008, mats["deck"], 0.014)
		_ring(map.geometry_root, 58.1, 4.4, 0.008, mats["deck"], 0.012)
		for radius: float in [14.0, 30.8, 33.8, 54.0, 58.15]:
			_ring(map.geometry_root, radius, 0.17, 0.038, mats["paint"], 0.16)
		for i: int in range(16):
			var direction: float = TAU * i / 16.0
			var rooted: Node3D = _section(map.geometry_root, "DeckJoint", Vector3.BACK.rotated(Vector3.UP, direction) * 32.3, direction)
			_box(rooted, Vector3.UP * 0.039, Vector3(0.08, 0.012, 2.72), mats["steel"])
	_perimeter(map, roof, rendered, mats)

	for i: int in range(4):
		var yaw: float = i * PI * 0.5
		var axis: Vector3 = Vector3.BACK.rotated(Vector3.UP, yaw)
		map.enemy_spawn_points.append(axis * 56.5)
		map.turret_pad_positions.append(axis * 23.0)
		map.turret_pad_positions.append(Vector3(-5.2, 0.0, 13.0).rotated(Vector3.UP, yaw))
		map.turret_pad_positions.append(Vector3(5.2, 0.0, 13.0).rotated(Vector3.UP, yaw))
		map.supply_drop_positions.append(Vector3(3.8, 0, 29.0).rotated(Vector3.UP, yaw))
		_room(map, roof, i, yaw + PI * 0.25, rendered, mats)
		_spoke(map, roof, axis, yaw, i, rendered, mats)
	map._spawn_common_pads_and_beacons(Color(0.38, 0.86, 0.94))
	if rendered:
		_reactor_hall(map.geometry_root, roof, mats)


static func build_reflection_sky(fallback: Sky) -> Sky:
	if not ResourceLoader.exists(WORKSHOP_HDRI):
		return fallback
	var photo := PanoramaSkyMaterial.new()
	photo.panorama = load(WORKSHOP_HDRI) as Texture2D
	photo.energy_multiplier = 0.94
	var sky := Sky.new()
	sky.sky_material = photo
	return sky


static func _materials() -> Dictionary:
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.28, 0.56, 0.61, 0.19)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.13
	return {
		"wall": _pbr("brushed_concrete_03", Color(0.80, 0.81, 0.79), 0.07, 0.74, 0.48),
		"steel": _pbr("metal_plate_02", Color(0.54, 0.59, 0.63), 0.42, 0.48, 0.75),
		"floor": _pbr("brushed_concrete_03", Color(0.72, 0.76, 0.75), 0.08, 0.81, 0.19),
		"deck": _pbr("blue_metal_plate", Color(0.56, 0.65, 0.69), 0.58, 0.54, 0.28),
		"paint": _pbr("metal_plate_02", Color(0.94, 0.75, 0.33), 0.12, 0.63, 0.35),
		"glass": glass,
		"white": IndustrialRigBuilder._make_emissive(Color(0.82, 0.95, 1.0), 1.15),
	}


static func _pbr(texture: String, tint: Color, metal: float, roughness: float, scale: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr".path_join(texture), texture, tint, metal, roughness, Vector3.ONE * scale)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.normal_scale = 0.62
	return mat


static func _slab(root: Node3D, body_name: String, radius: float, height: float, y: float) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = y
	body.add_child(collider)
	root.add_child(body)


static func _perimeter(map: OutpostAlphaMap, roof: Node3D, rendered: bool, mats: Dictionary) -> void:
	const SEGMENTS: int = 40
	var width: float = 2.0 * RADIUS * tan(PI / SEGMENTS) + 0.18
	for i: int in range(SEGMENTS):
		var yaw: float = TAU * i / SEGMENTS
		var axis: Vector3 = Vector3.BACK.rotated(Vector3.UP, yaw)
		var panel: Node3D = _section(map.geometry_root, "OuterWall_%02d" % i, axis * RADIUS, yaw)
		_block(map, panel, "Shell", Vector3.UP * CEILING * 0.5, Vector3(width, CEILING, 0.92))
		if not rendered:
			continue
		_box(panel, Vector3(0, 1.52, 0), Vector3(width, 3.05, 0.92), mats["wall"])
		_box(panel, Vector3(0, 0.30, -0.52), Vector3(width, 0.55, 0.22), mats["steel"])
		_box(panel, Vector3(width * 0.46, 1.51, -0.53), Vector3(0.33, 3.14, 0.34), mats["steel"])
		var upper: Node3D = _section(roof, "Upper", axis * RADIUS, yaw)
		_box(upper, Vector3(0, 5.40, 0), Vector3(width, 4.80, 0.90), mats["wall"])
		_box(upper, Vector3(0, 5.80, -0.51), Vector3(width, 0.48, 0.26), mats["steel"])
		_box(upper, Vector3(0, 6.13, -0.58), Vector3(width * 0.74, 0.065, 0.11), mats["white"])
		if i % 5 == 0:
			_light(map.geometry_root, axis * 59.0 + Vector3.UP * 6.3, Color(0.87, 0.94, 1.0), 3.0, 18.0, false)


static func _room(map: OutpostAlphaMap, roof: Node3D, index: int, yaw: float, rendered: bool, mats: Dictionary) -> void:
	var position: Vector3 = Vector3.BACK.rotated(Vector3.UP, yaw) * SECTOR_RADIUS
	var room: Node3D = _section(map.geometry_root, "Sector_%02d" % (index + 1), position, yaw)
	var cap: Node3D = _section(roof, "SectorCeiling", position, yaw)
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * SECTOR_SIZE.x * 0.5, 2.45, 0)
		_block(map, room, "SideWall", at, Vector3(0.48, 4.9, 14.2))
		var equipment := Vector3(side * 6.8, 0, -1.3)
		var barrel_at := Vector3(side * 7.65, 0.012, 3.8)
		_block(map, room, "Equipment", equipment + Vector3.UP * 0.65, Vector3(2.0, 1.3, 2.35))
		_block(map, room, "Barrel", barrel_at + Vector3.UP * 0.48, Vector3(0.69, 0.96, 0.69))
		map.exploration_salvage_points.append(room.to_global(Vector3(side * 4.75, 0, 2.85)))
		if rendered:
			_box(room, Vector3(side * 5.55, 0.015, 2.4), Vector3(5.3, 0.014, 5.1), mats["deck"])
			_box(room, Vector3(side * 2.90, 0.024, 2.4), Vector3(0.09, 0.014, 5.1), mats["paint"])
			_box(room, at - Vector3.UP * 0.6, Vector3(0.48, 3.7, 14.2), mats["wall"])
			_box(room, at - Vector3.UP * 1.94, Vector3(0.62, 0.55, 14.2), mats["steel"])
			_box(cap, Vector3(side * 4.7, 4.82, 0), Vector3(0.15, 0.10, 10), mats["white"])
			_prop(room, GENERATOR if index == 1 or index == 3 else CABINET, equipment, Vector3(1.85, 1.32, 2.25))
			_prop(room, PIPES, Vector3(side * 8.42, 0.24, 4), Vector3(0.70, 2.56, 3.15), PI * 0.5)
			var switch_path: String = PANEL_MODEL if ResourceLoader.exists(PANEL_MODEL) else CABINET
			_prop(room, switch_path, Vector3(side * 8.51, 1.20, -4.2), Vector3(0.52, 0.88, 0.54), -side * PI * 0.5)
			_light(room, Vector3(side * 4.7, 4.74, 0), Color(0.87, 0.95, 1.0), 3.6, 14.0, side < 0.0)
			_prop(cap, PIPES, Vector3(side * 7.4, 4.44, 0.0), Vector3(1.05, 0.41, 8.9))
			_prop(room, BARREL, barrel_at, Vector3(0.69, 0.96, 0.69), side * 0.62)
			_prop(room, TOOLBOX_MODEL, Vector3(side * 6.65, 1.34, -1.15), Vector3(0.45, 0.26, 0.28), side * 0.34)
	for end: float in [-1.0, 1.0]:
		var z: float = end * 7.08
		for side: float in [-1.0, 1.0]:
			var x: float = side * 5.70
			_block(map, room, "GlazedWall", Vector3(x, 2.45, z), Vector3(6.65, 4.9, 0.42))
			if rendered:
				_box(room, Vector3(x, 0.70, z), Vector3(6.65, 1.4, 0.46), mats["wall"])
				_box(room, Vector3(x, 2.55, z), Vector3(6.65, 2.4, 0.16), mats["glass"])
				_box(room, Vector3(x, 1.42, z), Vector3(6.65, 0.16, 0.52), mats["steel"])
				for post: float in [-2.14, 0.0, 2.14]:
					_box(room, Vector3(x + post, 2.55, z), Vector3(0.13, 2.50, 0.28), mats["steel"])
		var door := LaboratorySlidingDoor.new()
		door.name = "AccessInner" if end < 0.0 else "AccessOuter"
		door.position.z = z
		room.add_child(door)
		door.setup(mats.get("steel") as Material, mats.get("paint") as Material, rendered)
		map.static_obstacle_rects.append(_footprint(room, Vector3(0, 0, z), Vector3(LaboratorySlidingDoor.WIDTH, 0, 2.1)))
		if rendered:
			_light(room, Vector3(0.0, 6.65, z + end * 3.4), Color(1.0, 0.91, 0.76), 2.8, 16.0, false)
			_box(room, Vector3(0, 4.03, z), Vector3(5.6, 0.49, 0.55), mats["steel"])
			for face: float in [-1.0, 1.0]:
				_box(room, Vector3(0, 3.83, z + face * 0.31), Vector3(4.66, 0.08, 0.08), mats["white"])
				_sign(room, SECTORS[index], Vector3(0, 4.31, z + face * 0.33), 0.0 if face > 0 else PI)
	if rendered:
		_box(cap, Vector3(0, 4.98, 0), Vector3(18.5, 0.20, 14.6), mats["steel"])


static func _spoke(map: OutpostAlphaMap, roof: Node3D, axis: Vector3, yaw: float, index: int, rendered: bool, mats: Dictionary) -> void:
	var spoke: Node3D = _section(map.geometry_root, "AccessLane", axis * 28, yaw)
	for side: float in [-1.0, 1.0]:
		var cover := Vector3(side * 10.8, 0, -7.5)
		_block(map, spoke, "ConcreteCover", cover + Vector3.UP * 0.52, Vector3(2.95, 1.04, 0.85))
		if rendered:
			_prop(spoke, BARRIER, cover, Vector3(2.95, 1.04, 0.85))
			_box(spoke, Vector3(side * 4.85, 0.017, 0), Vector3(0.16, 0.023, 19.0), mats["paint"])
	var services: Node3D = _section(map.geometry_root, "ServiceIsland", axis * 42, yaw)
	for side: float in [-1.0, 1.0]:
		var equipment := Vector3(side * 8.5, 0, 0)
		_block(map, services, "ServiceCover", equipment + Vector3.UP * 0.56, Vector3(3.15, 1.12, 0.90))
		_block(map, services, "ServiceGenerator", equipment + Vector3(0.05, 0.52, 1.54), Vector3(1.66, 1.04, 1.84))
		if rendered:
			_prop(services, BARRIER, equipment, Vector3(3.15, 1.12, 0.90))
			_prop(services, GENERATOR, equipment + Vector3(0.05, 0, 1.54), Vector3(1.66, 1.04, 1.84))
	if not rendered:
		return
	var marker: Node3D = _section(roof, "LaneSign", axis * 50.5, yaw)
	_box(marker, Vector3(0, 6.48, 0), Vector3(11.7, 0.52, 1.75), mats["steel"])
	_box(marker, Vector3(0, 6.21, 0), Vector3(9.8, 0.10, 0.13), mats["white"])
	_sign(marker, "CORREDOR %02d" % (index + 1), Vector3(0, 6.48, -0.90), PI)
	_light(map.geometry_root, axis * 30.2 + Vector3.UP * 6.85, Color(0.91, 0.95, 1.0), 4.5, 23.0, true)
	_light(map.geometry_root, axis * 49.5 + Vector3.UP * 6.75, Color(1.0, 0.86, 0.66), 3.6, 20.0, false)
	_prop(roof, PIPES, axis * 35 + Vector3.UP * 6.34, Vector3(2.1, 1.2, 15), yaw)


static func _reactor_hall(root: Node3D, roof: Node3D, mats: Dictionary) -> void:
	_ring(roof, 12.05, 0.66, 6.45, mats["steel"], 0.73)
	_ring(roof, 11.98, 0.095, 6.22, mats["white"], 0.65)
	for i: int in range(8):
		var yaw: float = TAU * i / 8.0
		var axis: Vector3 = Vector3.BACK.rotated(Vector3.UP, yaw)
		_light(root, axis * 11.75 + Vector3.UP * 6.29, Color(0.88, 0.96, 1.0), 3.15, 16.0, i % 2 == 0)
		_light(root, axis * 22.8 + Vector3.UP * 7.14, Color(0.89, 0.96, 1.0), 2.15, 18.0, false)
		if i % 2 == 0:
			_sign(roof, "NÚCLEO  /  CORE", axis * 12.45 + Vector3.UP * 5.87, yaw)


static func _block(map: OutpostAlphaMap, root: Node3D, body_name: String, position: Vector3, size: Vector3) -> void:
	map._add_fortress_collider(root, body_name, position, size, OutpostAlphaMap.LAYER_COVER)
	map.static_obstacle_rects.append(_footprint(root, position, size))


static func _footprint(root: Node3D, at: Vector3, size: Vector3) -> Rect2:
	var center: Vector3 = root.to_global(at)
	var x: Vector3 = root.global_basis.x.abs() * size.x
	var z: Vector3 = root.global_basis.z.abs() * size.z
	var spread := Vector2(x.x + z.x, x.z + z.z)
	return Rect2(Vector2(center.x, center.z) - spread * 0.5, spread)


static func _section(root: Node3D, id: String, at: Vector3, yaw: float) -> Node3D:
	var section := Node3D.new()
	section.name = id
	section.position = at
	section.rotation.y = yaw
	root.add_child(section)
	return section


static func _prop(root: Node3D, path: String, at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	var holder: Node3D = _section(root, path.get_file().get_basename(), at, 0.0)
	AssetSwapHelper.attach_fitted_model(holder, path, size, false, yaw)


static func _disc(root: Node3D, radius: float, thickness: float, y: float, mat: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thickness
	mesh.radial_segments = 80
	_mount(root, mesh, Vector3.UP * y, mat)


static func _ring(root: Node3D, radius: float, width: float, y: float, mat: Material, flatness: float) -> void:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - width
	mesh.outer_radius = radius
	mesh.rings = 80
	mesh.ring_segments = 8
	var ring: MeshInstance3D = _mount(root, mesh, Vector3.UP * y, mat)
	ring.scale.y = flatness
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _box(root: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_mount(root, mesh, at, mat)


static func _mount(root: Node3D, mesh: Mesh, at: Vector3, mat: Material) -> MeshInstance3D:
	var result := MeshInstance3D.new()
	result.mesh = mesh
	result.material_override = mat
	result.position = at
	root.add_child(result)
	return result


static func _sign(root: Node3D, caption: String, at: Vector3, yaw: float) -> void:
	var sign := Label3D.new()
	sign.text = caption
	sign.font = FrontlineTheme.get_display_font()
	sign.font_size = 62
	sign.pixel_size = 0.008
	sign.outline_size = 4
	sign.double_sided = false
	sign.modulate = Color(0.87, 0.93, 0.94)
	sign.position = at
	sign.rotation.y = yaw
	root.add_child(sign)


static func _light(root: Node3D, at: Vector3, color: Color, energy: float, reach: float, shadow: bool) -> void:
	var light := SpotLight3D.new()
	light.position = at
	light.rotation.x = -PI * 0.5
	light.light_color = color
	light.light_energy = energy
	light.spot_range = reach
	light.spot_angle = 64.0
	light.spot_angle_attenuation = 0.67
	light.shadow_enabled = shadow
	root.add_child(light)
