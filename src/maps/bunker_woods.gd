class_name BunkerWoods
extends Node3D
## Mapa florestal com duas alturas físicas e uma travessia subterrânea.

const MAP_ID: StringName = &"bunker_woods"
const SURFACE: float = 6.0
const EXTENT: float = 56.0
const TUNNEL_HALF_WIDTH: float = 4.0
const DESCENT_START: float = 8.0
const DESCENT_END: float = 22.0
const DESCENT_SURFACE_COVER: float = 18.0
const ASCENT_START: float = 34.0
const ASCENT_END: float = 48.0
const BUNKER_FOOTPRINT := Rect2(-9.5, -11.5, 19, 19.5)
const DEFENSE_ZONE := Rect2(-18, -20, 36, 27)
const CORE_POSITION := Vector3(-4, SURFACE, -1.5)
const PORTAL_POSITION := Vector3(0, SURFACE, -6.6)
const LAB_AREA := Rect2(3.8, 22.0, 12.2, 12.0)
const LAB_PANELS: Array[Vector3] = [Vector3(2.9, SURFACE, 6.25), Vector3(2.65, 0, 27.5)]
const BROADLEAF := "res://assets/models/nature/woods_tree/woods_tree.glb"
const PINE := "res://assets/models/nature/pine_sapling_small/pine_sapling_small_1k.gltf"
const FERN := "res://assets/models/nature/fern_02/fern_02_1k.gltf"
const SHRUB := "res://assets/models/nature/shrub_02/shrub_02_1k.gltf"
const ROCK := "res://assets/models/nature/rock_07/rock_07_1k.gltf"
const TRUNK := "res://assets/models/nature/dead_tree_trunk/dead_tree_trunk_1k.gltf"
const LAMP := "res://assets/models/environment/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"
const WARM_ASSETS: Array[String] = [
	BROADLEAF, PINE, FERN, SHRUB, ROCK, TRUNK, LAMP,
	CircularLaboratoryBuilder.CABINET, CircularLaboratoryBuilder.PANEL_MODEL,
	CircularLaboratoryBuilder.TOOLBOX_MODEL, ExpeditionLaboratory.MICROSCOPE,
	"res://assets/shaders/woods_bunker_concrete.gdshader", "res://assets/shaders/forest_terrain.gdshader",
	"res://assets/textures/pbr/forest_terrain_masks.png",
]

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
var _lab_door: LaboratorySlidingDoor
var _lab_unlocked: bool = false
var _last_supported_position: Dictionary = {}


static func surface_height(x: float, z: float) -> float:
	var edge: float = smoothstep(10.0, 25.0, maxf(absf(x), -z - 12.0))
	var relief: float = sin(x * 0.121 + z * 0.054) * 1.02 + cos(z * 0.15 - x * 0.064) * 0.91
	var flank: float = smoothstep(8.6, 12.4, absf(x)) * (1.0 - smoothstep(13.5, 24.0, absf(x)))
	var along_bunker: float = 1.0 - smoothstep(4.0, 12.0, absf(z + 3.3))
	return SURFACE + edge * relief + flank * along_bunker * 2.8


static func can_build_at(position: Vector3) -> bool:
	return position.y >= SURFACE - 0.7 and DEFENSE_ZONE.has_point(Vector2(position.x, position.z))


func _ready() -> void:
	set_process(false)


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
		Vector2(-15,-12), Vector2(-14,-4), Vector2(-13,3), Vector2(-11,-18), Vector2(-4,-17),
		Vector2(3,-17), Vector2(12,-16), Vector2(15,-6), Vector2(15,2), Vector2(5,4),
	])
	if _rendered:
		_materials = _make_materials()
		_previous_occlusion = get_viewport().use_occlusion_culling
		get_viewport().use_occlusion_culling = true
	_build_terrain()
	_build_bunker()
	_build_tunnel()
	_build_laboratory()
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
	var underground: bool = _lower_floor_at(Vector2(p.x, p.z)) < SURFACE - 0.5 and p.y < SURFACE - 0.4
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
			var over_center: bool = x >= -TUNNEL_HALF_WIDTH and x < TUNNEL_HALF_WIDTH
			var in_shaft: bool = over_center and ((z >= DESCENT_START and z < DESCENT_SURFACE_COVER)
				or (z >= ASCENT_START and z < ASCENT_END))
			if in_shaft:
				continue
			var terrain_lid: bool = x >= -10 and x < 18 and z >= DESCENT_SURFACE_COVER and z < ASCENT_START
			var tool: SurfaceTool = over_tunnel if terrain_lid else ground
			var a := Vector3(x, surface_height(x, z), z)
			var b := Vector3(x + 2, surface_height(x + 2, z), z)
			var c := Vector3(x + 2, surface_height(x + 2, z + 2), z + 2)
			var d := Vector3(x, surface_height(x, z + 2), z + 2)
			for vertex: Vector3 in [a, b, c, a, c, d]:
				tool.add_vertex(vertex)
	var bedrock: StaticBody3D = _solid(terrain, "Subsoil", Vector3(0, -1.0, 0), Vector3(112, 0.80, 112))
	bedrock.add_to_group(&"woods_nonwalkable_roof")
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
	var rock: ConcavePolygonShape3D = surface.create_trimesh_shape()
	rock.backface_collision = true
	hitbox.shape = rock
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
	_box(bunker, Vector3(0, 9.83, -11.98), Vector3(5.2, 0.61, 0.16), steel)
	CircularLaboratoryBuilder._sign(bunker, "BUNKER  //  B-07", Vector3(0, 9.84, -12.075), PI)
	for side: float in [-1.0, 1.0]:
		_box(bunker, Vector3(side * 7.92, 7.50, -11.73), Vector3(2.75, 3.0, 0.29), wall)
		_box(bunker, Vector3(side * 6.76, 6.24, -11.88), Vector3(5.5, 0.43, 0.48), wall)
		_box(roofs, Vector3(side * 6.25, 11.10, -8.6), Vector3(6.4, 0.33, 4.8), wall)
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
		if i < 2:
			for side: float in [-1.0, 1.0]:
				if i == 1 and side > 0:
					for interval: Vector2 in [Vector2(21.85, 25.06), Vector2(29.94, 34.15)]:
						_solid(tunnel, "LabJamb", Vector3(4.05, 2.22, (interval.x + interval.y) * 0.5),
							Vector3(0.52, 4.68, interval.y - interval.x), wall)
					continue
				var side_pos: Vector3 = middle + Vector3(side * 4.05, 2.22, 0)
				var side_wall: StaticBody3D = _solid(tunnel, "PassageWall", side_pos,
					Vector3(0.52, 4.68, length + 0.42), wall, false, pitch)
				_occluder(side_wall, Vector3(0.35, 4.42, length))
				_box(tunnel, side_pos - Vector3(side * 0.29, 1.91, 0), Vector3(0.12, 0.27, length + 0.10), steel, pitch)
		else:
			_stair_retaining_walls(wall, steel, pitch)
		if i != 2:
			var roof_end: Vector3 = a.lerp(b, (DESCENT_SURFACE_COVER - a.z) / (b.z - a.z)) if i == 0 else b
			var roof_at: Vector3 = a.lerp(roof_end, 0.5) + Vector3.UP * 4.51
			var roof_size := Vector3(8.58, 0.51, a.distance_to(roof_end) + 0.94)
			var slab: StaticBody3D = _solid(tunnel, "PassageRoof%d" % i, roof_at, roof_size, null, false, pitch)
			slab.add_to_group(&"woods_nonwalkable_roof")
			_box(roofs, roof_at, roof_size, _materials.get("moss") if i == 0 else wall, pitch)
	_solid(tunnel, "ExitHeadwall", Vector3(0, 5.43, ASCENT_START - 0.13), Vector3(8.6, 1.79, 0.63), wall)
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
		_pipe(Vector3(-3.55, 3.61, 22.0), Vector3(-3.55, 3.61, 33.6), 0.09, steel)
		_pipe(Vector3(-3.31, 3.66, 22.0), Vector3(-3.31, 3.66, 33.6), 0.055, steel)
		_pipe(Vector3(-3.55, 9.61, 8.1), Vector3(-3.55, 3.61, 22.0), 0.09, steel)
		for z: float in [22.5, 26.0, 29.5, 33.0]:
			_box(tunnel, Vector3(-3.51, 3.9, z), Vector3(0.65, 0.71, 0.12), steel)


func _build_laboratory() -> void:
	var room := Node3D.new()
	room.name = "LaboratorioB07"
	tunnel.add_child(room)
	var concrete: Material = _materials.get("interior")
	var steel: Material = _materials.get("steel")
	var deck: Material = _materials.get("lab_deck")
	_solid(room, "LabFloor", Vector3(10, -0.2, 28), Vector3(12.4, 0.4, 12.05), deck, false, 0.0, OutpostAlphaMap.LAYER_WORLD_STATIC)
	for z: float in [22.0, 34.0]:
		_solid(room, "LabWall", Vector3(10.0, 2.15, z), Vector3(12.4, 4.3, 0.52), concrete)
	_solid(room, "LabWall", Vector3(16.0, 2.15, 28), Vector3(0.52, 4.3, 12.2), concrete)
	var ceiling := _solid(room, "LabCeiling", Vector3(10, 4.51, 28), Vector3(12.4, 0.52, 12.5))
	ceiling.add_to_group(&"woods_nonwalkable_roof")
	_box(roofs, ceiling.position, Vector3(12.4, 0.52, 12.5), concrete)
	_solid(room, "LabLintel", Vector3(4.05, 4.12, 27.5), Vector3(0.48, 0.6, 4.96), steel)
	_lab_door = LaboratorySlidingDoor.new()
	_lab_door.name = "LabBulkhead"
	_lab_door.position = Vector3(4.05, 0, 27.5)
	_lab_door.rotation.y = PI * 0.5
	_lab_door.access_enabled = false
	room.add_child(_lab_door)
	_lab_door.setup(steel, concrete, _rendered)
	for at: Vector3 in [Vector3(11, 0, 23.5), Vector3(11, 0, 31.4), Vector3(14.85, 0, 27.8)]:
		_solid(room, "LabEquipment", at + Vector3.UP * 0.48, Vector3(2.8, 0.96, 0.95))
		if _rendered:
			var table := Node3D.new()
			table.position = at
			room.add_child(table)
			AssetSwapHelper.attach_fitted_model(table, CircularLaboratoryBuilder.CABINET, Vector3(2.8, 0.96, 0.95), false)
			AssetSwapHelper.attach_fitted_model(table, ExpeditionLaboratory.MICROSCOPE,
				Vector3(0.55, 0.62, 0.60), true, 0.5, 0.97)
			CircularLaboratoryBuilder._prop(table, CircularLaboratoryBuilder.TOOLBOX_MODEL,
				Vector3(-0.85, 0.96, 0.04), Vector3(0.62, 0.33, 0.45), -0.12)
	if not _rendered:
		return
	var locked := IndustrialRigBuilder._make_emissive(Color(1.0, 0.2, 0.11), 1.0)
	var ready := IndustrialRigBuilder._make_emissive(Color(0.17, 0.96, 0.65), 1.0)
	_lab_door.add_access_indicators(ready, locked)
	CircularLaboratoryBuilder._sign(room, "LABORATÓRIO B-07", Vector3(3.74, 4.11, 27.5), -PI * 0.5)
	CircularLaboratoryBuilder._sign(room, "B-07   /   ANÁLISE DE AMOSTRAS", Vector3(10.2, 2.58, 22.28), 0.0)
	for z: float in [22.29, 33.71]:
		_box(room, Vector3(10.05, 0.34, z), Vector3(11.55, 0.57, 0.18), steel)
		_box(room, Vector3(10.05, 3.38, z), Vector3(11.55, 0.33, 0.20), steel)
	for y: float in [2.99, 3.35]:
		_pipe(Vector3(15.54, y, 22.35), Vector3(15.54, y, 33.65), 0.10, steel)
	for z: float in [23.3, 27.4, 31.5]:
		_box(room, Vector3(15.55, 3.17, z), Vector3(0.33, 0.68, 0.13), steel)
	for panel: Vector3 in LAB_PANELS:
		_box(self, panel + Vector3.UP * 0.4, Vector3(0.29, 0.81, 0.32), steel)
		CircularLaboratoryBuilder._prop(self, CircularLaboratoryBuilder.PANEL_MODEL,
			panel + Vector3.UP * 0.78, Vector3(0.61, 0.66, 0.43), PI)
		_box(self, panel + Vector3(0, 1.48, -0.18), Vector3(0.24, 0.055, 0.03), ready)
		var sign := Label3D.new()
		sign.text = "ACESSO AO LAB"
		sign.font_size = 44
		sign.pixel_size = 0.0029
		sign.position = panel + Vector3(0, 1.65, -0.25)
		sign.rotation.y = PI
		add_child(sign)
	for at: Vector3 in [Vector3(7.3, 3.32, 28.2), Vector3(11.1, 3.35, 24.0), Vector3(13.2, 3.33, 31.1)]:
		CircularLaboratoryBuilder._prop(roofs, LAMP, at + Vector3.UP * 0.09, Vector3(0.63, 0.82, 0.63))
		CircularLaboratoryBuilder._light(lighting, at, Color(0.79, 0.91, 1.0), 4.0, 8.0, false)
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(10.9, 2.9, 28.4)
	bounce.light_color = Color(0.70, 0.91, 1.0)
	bounce.light_energy = 1.1
	bounce.omni_range = 6.5
	lighting.add_child(bounce)


func can_unlock_lab(player: PlayerSoldier) -> bool:
	if _lab_unlocked or player.life_state != PlayerSoldier.LifeState.ALIVE:
		return false
	return LAB_PANELS.any(func(panel: Vector3) -> bool: return player.global_position.distance_squared_to(panel) <= 5.3)


func try_unlock_lab(player: PlayerSoldier) -> bool:
	if not NetworkManager.is_host() or not can_unlock_lab(player):
		return false
	_sync_lab_access.rpc()
	var world := _map.get_parent().get_parent() as MatchWorld
	if world != null:
		for at: Vector3 in [Vector3(8.35, 0, 24.6), Vector3(13.1, 0, 29.6)]:
			world.spawn_supply_crate_server(at, 32, 20.0, true)
		world._broadcast_radio_rpc.rpc("B-07", "Laboratório liberado. Suprimentos no nível subterrâneo.")
	return true


@rpc("authority", "call_local", "reliable")
func _sync_lab_access() -> void:
	_lab_unlocked = true
	_lab_door.access_enabled = true


func _lower_floor_at(point: Vector2) -> float:
	if LAB_AREA.has_point(point):
		return 0.0
	if absf(point.x) <= 4.34 and point.y >= DESCENT_START and point.y <= ASCENT_END:
		if point.y < DESCENT_END:
			return SURFACE * (DESCENT_END - point.y) / (DESCENT_END - DESCENT_START)
		if point.y > ASCENT_START:
			return SURFACE * (point.y - ASCENT_START) / (ASCENT_END - ASCENT_START)
		return 0.0
	return surface_height(point.x, point.y)


func recover_if_outside(player: PlayerSoldier) -> bool:
	var at: Vector3 = player.global_position
	var point := Vector2(at.x, at.z)
	if maxf(absf(at.x), absf(at.z)) < EXTENT - 0.1 and at.y >= _lower_floor_at(point) - 0.62:
		if player.is_on_floor():
			_last_supported_position[player.peer_id] = at
		return false
	var fallback: Vector3 = _map.player_spawn_points[0]
	player.global_position = _last_supported_position.get(player.peer_id, fallback)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	return true


func _stair_retaining_walls(concrete: Material, steel: Material, pitch: float) -> void:
	for side: float in [-1.0, 1.0]:
		for i: int in 7:
			var start: float = ASCENT_START + i * 2.0
			var y: float = SURFACE * float(i) / 7.0 - 0.2
			var height: float = SURFACE + 0.66 - y
			_solid(tunnel, "StairRetainingWall", Vector3(side * 4.06, y + height * 0.5, start + 1.0),
				Vector3(0.59, height, 2.06), concrete)
		_box(tunnel, Vector3(side * 4.06, 6.67, 41), Vector3(0.72, 0.16, 14.12), _materials.get("moss"))
		_box(tunnel, Vector3(side * 3.63, 4.06, 41), Vector3(0.095, 0.10, 15.2), steel, pitch)
		for i: int in range(1, 7):
			_box(tunnel, Vector3(side * 3.69, float(i) * SURFACE / 7.0 + 0.62, ASCENT_START + 2.0 * i),
				Vector3(0.13, 0.89, 0.11), steel)


func _pipe(a: Vector3, b: Vector3, radius: float, material: Material) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 14
	var pipe := MeshInstance3D.new()
	pipe.mesh = mesh
	pipe.material_override = material
	var direction: Vector3 = (b - a).normalized()
	pipe.basis = Basis(Quaternion(Vector3.UP, direction))
	pipe.position = (a + b) * 0.5
	tunnel.add_child(pipe)


func _build_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 40777
	var trees: Array[Dictionary] = []
	var rocks: Array[Dictionary] = []
	for point: Vector2 in [
		Vector2(-3.4,-25.8), Vector2(4.6,-26.0), Vector2(-6.3,-21.6), Vector2(7.3,-22.4),
		Vector2(-11,-24), Vector2(10,-27),
		Vector2(-11.5,-9.3), Vector2(11.5,-10.7), Vector2(-16,9), Vector2(15,10),
		Vector2(-29,-24), Vector2(27,18), Vector2(-7.7,40), Vector2(8.3,47),
		Vector2(-2.8,27), Vector2(4.5,28), Vector2(-4.8,32.5),
	]:
		_add_tree(trees, point, rng.randf_range(11.0, 15.2), rng.randf_range(0.0, TAU), true)
	for i: int in 285:
		var point := Vector2(rng.randf_range(-53, 53), rng.randf_range(-53, 53))
		if not _allows_tree(point):
			continue
		if trees.any(func(tree: Dictionary) -> bool:
			return Vector2(tree["at"].x, tree["at"].z).distance_to(point) < 4.1):
			continue
		_add_tree(trees, point, rng.randf_range(8.0, 13.5), rng.randf_range(0.0, TAU), i % 3 != 0)
	for i: int in 38:
		var point := Vector2(rng.randf_range(-52, 52), rng.randf_range(-52, 52))
		if not _allows_tree(point) or DEFENSE_ZONE.grow(3.0).has_point(point):
			continue
		_add_rock(rocks, point, rng.randf_range(1.45, 3.45), rng.randf_range(0.0, TAU))
	for point: Vector2 in [Vector2(-33,-18), Vector2(-32,-28), Vector2(29,27), Vector2(30,31),
		Vector2(-9,-12.5), Vector2(10,-12), Vector2(-6.7,46), Vector2(6.8,46)]:
		_add_rock(rocks, point, 3.2, rng.randf_range(0.0, TAU))
	if not _rendered:
		return
	var broadleaf: Array[Dictionary] = trees.filter(func(tree: Dictionary) -> bool: return tree["broadleaf"])
	var pines: Array[Dictionary] = trees.filter(func(tree: Dictionary) -> bool: return not tree["broadleaf"])
	for i: int in 40:
		var angle: float = TAU * float(i) / 40.0
		var radius: float = 63.5 + rng.randf_range(0, 8)
		var point := Vector2(cos(angle), sin(angle)) * radius
		if absf(point.x) < 54.5 and absf(point.y) < 54.5:
			continue
		broadleaf.append({"at": Vector3(point.x, surface_height(point.x, point.y) - 0.8, point.y),
			"height": rng.randf_range(12.1, 17.2), "yaw": rng.randf_range(0.0, TAU)})
	_batch(BROADLEAF, broadleaf, "Broadleaf", 11.1, 95.0, true)
	_batch(PINE, pines, "Pines", 6.8, 86.0, true)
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
	for side: float in [-1.0, 1.0]:
		for z: int in range(-34, 49, 4):
			for _cluster: int in 7:
				var x: float = side * rng.randf_range(12.0, 24.0)
				var depth: float = z + rng.randf_range(-1.5, 1.5)
				var sample := {"at": Vector3(x, surface_height(x, depth) - 0.07, depth),
					"height": rng.randf_range(0.49, 1.17), "yaw": rng.randf_range(0.0, TAU)}
				if _cluster % 2 == 0:
					ferns.append(sample)
				else:
					shrubs.append(sample)
	for x: int in range(-8, 9, 2):
		var point := Vector3(x + rng.randf_range(-0.4, 0.4), 11.05, rng.randf_range(-10.5, -7.6))
		var holder := Node3D.new()
		holder.position = point
		roofs.add_child(holder)
		AssetSwapHelper.attach_fitted_model(holder, FERN if x % 4 == 0 else SHRUB,
			Vector3(1.85, rng.randf_range(0.42, 0.82), 1.85), true, rng.randf_range(0.0, TAU))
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


func _add_tree(trees: Array[Dictionary], point: Vector2, height: float, yaw: float, broadleaf: bool) -> void:
	var at := Vector3(point.x, surface_height(point.x, point.y) - 0.06, point.y)
	trees.append({"at": at, "height": height, "yaw": yaw, "broadleaf": broadleaf})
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
		var tile_origin := Vector3(tile.x * 16.0 + 8.0, 0, tile.y * 16.0 + 8.0)
		(tiles[tile] as Array).append(Transform3D(basis, at - tile_origin - basis * center))
	for tile: Vector2i in tiles:
		var tile_origin := Vector3(tile.x * 16.0 + 8.0, 0, tile.y * 16.0 + 8.0)
		var transforms: Array = tiles[tile]
		var casts_near_shadow: bool = shadows and maxf(absf(tile_origin.x), absf(tile_origin.z)) < 52.0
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
			batch.position = tile_origin
			batch.material_override = part["material"]
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if casts_near_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			batch.visibility_range_end = distance
			batch.lod_bias = 0.54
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
	forest.set_shader_parameter("terrain_masks", load(OutpostAlphaMap.FOREST_TERRAIN_MASKS_PATH))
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
		"lab_deck": CircularLaboratoryBuilder._pbr("metal_plate_02", Color(0.40, 0.51, 0.55), 0.22, 0.58, 0.74),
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

