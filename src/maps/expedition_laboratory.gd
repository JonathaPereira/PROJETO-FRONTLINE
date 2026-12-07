class_name ExpeditionLaboratory
extends RefCounted
## Instalação de pesquisa construída em torno de uma rota de serviço, com desvios e portas físicas.

const MAP_ID: StringName = &"iris_expedition"
const HEIGHT: float = 6.8
const CORE_POSITION := Vector3(28.0, 0.0, -40.5)
const CONSOLE_POSITION := Vector3(20.0, 0.0, -36.0)
const DECKS: Array[Rect2i] = [
	Rect2i(-54, 24, 22, 14), Rect2i(-32, 28, 12, 6),
	Rect2i(-20, 23, 22, 15), Rect2i(-15, 16, 17, 7), Rect2i(-15, 38, 12, 5), Rect2i(-8, 4, 6, 12),
	Rect2i(-16, -16, 26, 20), Rect2i(-22, -14, 6, 8), Rect2i(10, -10, 12, 6),
	Rect2i(22, -16, 20, 22), Rect2i(25, -20, 17, 4), Rect2i(42, -14, 5, 9), Rect2i(32, -26, 6, 6),
	Rect2i(8, -49, 42, 18), Rect2i(12, -54, 38, 5), Rect2i(8, -31, 38, 5),
	Rect2i(0, -48, 8, 12), Rect2i(50, -46, 8, 12), Rect2i(30, -60, 14, 6),
]
const CIRCUIT_DECKS: Array[Rect2i] = [
	Rect2i(2, 26, 29, 6), Rect2i(31, 26, 6, 6), Rect2i(31, 6, 6, 20),
	Rect2i(-11, -35, 6, 19), Rect2i(-5, -35, 13, 6),
]
const CIRCUIT_GATES: Array[Vector3] = [
	Vector3(5, 0, 29), Vector3(34, 0, 10), Vector3(-8, 0, -20), Vector3(4, 0, -32),
]
const ENCOUNTER_ROOMS: Array[Rect2] = [
	Rect2(-19, 17, 20, 20), Rect2(-15, -15, 24, 18), Rect2(23, -19, 18, 24),
]
const ENTRY_DOORS: Array[Vector3] = [
	Vector3(-30, 0, 31), Vector3(-5, 0, 10), Vector3(16, 0, -7), Vector3(35, 0, -23),
]
const SALVAGE: Array[Vector3] = [
	Vector3(-11, 0, 21), Vector3(-6, 0, 41.5),
	Vector3(-20, 0, -12), Vector3(5, 0, -5),
	Vector3(44.4, 0, -7.2), Vector3(27, 0, -16),
]
const REACTOR_AREA := Rect2(8, -54, 42, 28)
const MICROSCOPE: String = "res://assets/models/environment/vintage_microscope/vintage_microscope_1k.gltf"
const CHEST: String = "res://assets/models/environment/metal_tool_chest/metal_tool_chest_1k.gltf"
const COMPRESSOR: String = "res://assets/models/environment/old_military_compressor/old_military_compressor_1k.gltf"
const LAMP: String = "res://assets/models/environment/hanging_industrial_lamp/hanging_industrial_lamp_1k.gltf"
const PIPES_MODULAR: String = "res://assets/models/environment/modular_industrial_pipes_01/modular_industrial_pipes_01_1k.gltf"
const POWER_BOX: String = "res://assets/models/environment/power_box_01/power_box_01_1k.gltf"
const UTILITY_BOX: String = "res://assets/models/environment/utility_box_02/utility_box_02_1k.gltf"
const TOOLBOX: String = "res://assets/models/environment/metal_toolbox/metal_toolbox_1k.gltf"
const CRATE_WOOD: String = "res://assets/models/environment/wooden_crate_01/wooden_crate_01_1k.gltf"
const BARREL_PBR: String = "res://assets/models/environment/barrel_01/Barrel_01_1k.gltf"
const SCIFI_POD: String = "res://assets/models/environment/scifi_pod.glb"
const SCIFI_CONTAINER: String = "res://assets/models/environment/scifi_container.glb"
const RELAY_TERMINAL: String = "res://assets/models/environment/relay_terminal.glb"


static func is_defense_position(position: Vector3) -> bool:
	return REACTOR_AREA.grow(-1.6).has_point(Vector2(position.x, position.z))


static func build(map: OutpostAlphaMap) -> void:
	map.static_obstacle_rects.clear()
	map.elevated_decks.clear()
	map.skybridges.clear()
	map.drop_pod_landing_points.clear()
	map.explosive_barrel_spawn_points.clear()
	map.is_enclosed_map = true
	map.map_half_extent = 64.0
	map.player_speed_multiplier = 1.0
	map.player_dash_cd_multiplier = 1.0
	map.enemy_speed_multiplier = 1.0
	map.core_spawn_position = CORE_POSITION
	map.player_spawn_points = [Vector3(-48, 0, 29), Vector3(-48, 0, 33), Vector3(-44, 0, 29), Vector3(-44, 0, 33)]
	map.enemy_spawn_points = [Vector3(3, 0, -42), Vector3(54, 0, -40), Vector3(37, 0, -56)]
	map.turret_pad_positions = [
		Vector3(13, 0, -41), Vector3(18, 0, -47), Vector3(19, 0, -33), Vector3(25, 0, -49),
		Vector3(25, 0, -31), Vector3(32, 0, -46), Vector3(33, 0, -34), Vector3(40, 0, -46),
		Vector3(41, 0, -37), Vector3(43, 0, -31),
	]
	map.supply_drop_positions = [Vector3(15, 0, -50), Vector3(46, 0, -50), Vector3(45, 0, -29)]
	var root: Node3D = map.geometry_root
	var roof := Node3D.new()
	roof.name = "IrisCeiling"
	root.add_child(roof)
	map.interior_roof_root = roof
	var rendered: bool = not DisplayServer.get_name().to_lower().contains("headless")
	var mats: Dictionary = _materials() if rendered else {}
	var grid: Dictionary = {}
	map.expedition_decks.assign(DECKS)
	var has_circuit: bool = NetworkManager.is_network_session_active
	if has_circuit:
		map.expedition_decks.append_array(CIRCUIT_DECKS)
	for index: int in map.expedition_decks.size():
		var deck: Rect2i = map.expedition_decks[index]
		var center: Vector2 = Rect2(deck).get_center()
		var at := Vector3(center.x, 0.0, center.y)
		var size := Vector3(deck.size.x, 0.50, deck.size.y)
		map._add_fortress_collider(root, "Deck_%02d" % index, at - Vector3.UP * 0.25, size)
		map._add_fortress_collider(root, "Ceiling_%02d" % index, at + Vector3.UP * (HEIGHT + 0.25), size)
		if rendered:
			_box(root, at - Vector3.UP * 0.26, Vector3(size.x, 0.50, size.z), mats["deck" if mini(deck.size.x, deck.size.y) <= 6 else "floor"])
			_box(roof, at + Vector3.UP * (HEIGHT + 0.25), size, mats["steel"])
		for x: int in range(deck.position.x, deck.end.x):
			for z: int in range(deck.position.y, deck.end.y):
				grid[Vector2i(x, z)] = true
	_boundary(map, roof, grid, rendered, mats)
	_doors(root, rendered, mats)
	_furnish(map, roof, rendered, mats)
	if has_circuit:
		_build_circuit(root, roof, rendered, mats)
	map._spawn_common_pads_and_beacons(Color(0.36, 0.78, 0.85))


static func _materials() -> Dictionary:
	var mats: Dictionary = CircularLaboratoryBuilder._materials()
	mats["wall"] = CircularLaboratoryBuilder._pbr("brushed_concrete_03", Color(0.66, 0.76, 0.81), 0.02, 0.87, 0.38)
	mats["wall"].normal_scale = 0.14
	mats["floor"].albedo_color = Color(0.44, 0.52, 0.56)
	mats["floor"].normal_scale = 0.23
	mats["steel"].normal_scale = 0.31
	mats["panel"] = CircularLaboratoryBuilder._pbr("metal_plate_02", Color(0.24, 0.45, 0.50), 0.24, 0.68, 0.32)
	mats["panel"].normal_scale = 0.26
	mats["guide"] = IndustrialRigBuilder._make_emissive(Color(0.15, 0.67, 0.83), 0.57)
	mats["yellow"] = IndustrialRigBuilder._make_emissive(Color(0.90, 0.57, 0.22), 0.56)
	mats["locked"] = IndustrialRigBuilder._make_emissive(Color(0.94, 0.21, 0.11), 0.84)
	return mats


static func _boundary(map: OutpostAlphaMap, roof: Node3D, grid: Dictionary, rendered: bool, mats: Dictionary) -> void:
	var rows: Dictionary = {}
	for cell: Vector2i in grid:
		for side: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			if grid.has(cell + side):
				continue
			var along_x: bool = side.y != 0
			var line: int = cell.y + maxi(0, side.y) if along_x else cell.x + maxi(0, side.x)
			var key := Vector3i(int(along_x), line, side.y if along_x else side.x)
			if not rows.has(key):
				rows[key] = []
			(rows[key] as Array).append(cell.x if along_x else cell.y)
	for key: Vector3i in rows:
		var starts: Array = rows[key]
		starts.sort()
		var first: int = starts[0]
		var end: int = first
		for index: int in range(1, starts.size()):
			var next: int = starts[index]
			if next != end + 1:
				_wall(map, roof, key, first, end + 1, rendered, mats)
				first = next
			end = next
		_wall(map, roof, key, first, end + 1, rendered, mats)


static func _wall(map: OutpostAlphaMap, roof: Node3D, key: Vector3i, first: int, end: int, rendered: bool, mats: Dictionary) -> void:
	var along_x: bool = key.x != 0
	var midpoint: float = (first + end) * 0.5
	var at := Vector3(midpoint, 0.0, key.y) if along_x else Vector3(key.y, 0.0, midpoint)
	var width: float = end - first + 0.18
	var root: Node3D = map.geometry_root
	var yaw: float = 0.0 if along_x else PI * 0.5
	var wall := Node3D.new()
	wall.position = at
	wall.rotation.y = yaw
	root.add_child(wall)
	map._add_fortress_collider(wall, "Wall", Vector3.UP * HEIGHT * 0.5, Vector3(width, HEIGHT, 0.50), OutpostAlphaMap.LAYER_COVER)
	if not rendered:
		return
	_box(wall, Vector3.UP * 1.48, Vector3(width, 2.96, 0.50), mats["wall"])
	_box(wall, Vector3.UP * 0.62, Vector3(width, 1.13, 0.62), mats["panel"])
	_box(wall, Vector3.UP * 0.19, Vector3(width, 0.34, 0.70), mats["steel"])
	_box(wall, Vector3.UP * 1.18, Vector3(width, 0.075, 0.66), mats["steel"])
	_box(wall, Vector3.UP * 2.89, Vector3(width, 0.13, 0.60), mats["panel"])
	var cap := Node3D.new()
	cap.position = at
	cap.rotation.y = yaw
	roof.add_child(cap)
	_box(cap, Vector3.UP * 4.88, Vector3(width, 3.84, 0.50), mats["wall"])
	_box(cap, Vector3.UP * 4.88, Vector3(width, 0.42, 0.70), mats["steel"])
	var inside: float = -float(key.z)
	for stud: int in range(3, int(width), 5):
		if stud > width - 0.8:
			break
		var rib: float = stud - width * 0.5
		_box(wall, Vector3(rib, 1.51, inside * 0.14), Vector3(0.32, 2.94, 0.61), mats["steel"])
		_box(cap, Vector3(rib, 4.88, inside * 0.14), Vector3(0.32, 3.80, 0.61), mats["steel"])
		_box(wall, Vector3(rib, 1.94, inside * 0.47), Vector3(0.12, 0.86, 0.09), mats["guide"])


static func _doors(root: Node3D, rendered: bool, mats: Dictionary) -> void:
	var captions: Array[String] = ["A1  //  ANÁLISE", "M2  //  MANUTENÇÃO", "C3  //  CONTENÇÃO", "R4  //  REATOR"]
	for i: int in ENTRY_DOORS.size():
		var yaw: float = PI * 0.5 if i % 2 == 0 else 0.0
		_add_gate(root, "IrisGate%d" % i, ENTRY_DOORS[i], yaw, captions[i], i == 0, rendered, mats)


static func _add_gate(
	root: Node3D, gate_name: String, position: Vector3, yaw: float, caption: String,
	available: bool, rendered: bool, mats: Dictionary
) -> void:
	var gate := LaboratorySlidingDoor.new()
	gate.name = gate_name
	gate.position = position
	gate.rotation.y = yaw
	gate.access_enabled = available
	root.add_child(gate)
	gate.setup(mats.get("steel") as Material, mats.get("paint") as Material, rendered)
	for side: float in [-1.0, 1.0]:
		var jamb_at := Vector3(side * 2.80, HEIGHT * 0.5, 0)
		var jamb_size := Vector3(0.89, HEIGHT, 0.50)
		var jamb := StaticBody3D.new()
		jamb.position = jamb_at
		jamb.collision_layer = 2
		jamb.collision_mask = 0
		var collider := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = jamb_size
		collider.shape = shape
		jamb.add_child(collider)
		gate.add_child(jamb, true)
		if rendered:
			_box(gate, jamb_at, jamb_size, mats["steel"])
			_box(gate, Vector3(side * 2.40, 1.7, 0), Vector3(0.15, 3.4, 0.59), mats["paint"])
	if rendered:
		gate.add_access_indicators(mats["guide"], mats["locked"])
		_box(gate, Vector3(0, 4.3, 0), Vector3(5.10, 0.70, 0.64), mats["steel"])
		for side: float in [-1.0, 1.0]:
			CircularLaboratoryBuilder._sign(gate, caption, Vector3(0, 4.46, side * 0.35), 0.0 if side > 0.0 else PI)
		_box(gate, Vector3(0, 3.97, 0), Vector3(4.75, 0.08, 0.75), mats["white"])


static func _build_circuit(root: Node3D, roof: Node3D, rendered: bool, mats: Dictionary) -> void:
	var captions: Array[String] = ["LESTE // CONTENÇÃO", "LESTE // ANÁLISE", "OESTE // REATOR", "OESTE // MANUTENÇÃO"]
	for index: int in CIRCUIT_GATES.size():
		var yaw: float = PI * 0.5 if index in [0, 3] else 0.0
		_add_gate(root, "IrisCircuitGate%d" % index, CIRCUIT_GATES[index], yaw, captions[index], false, rendered, mats)
	if not rendered:
		return
	for at: Vector3 in [
		Vector3(10, 0, 29), Vector3(22, 0, 29), Vector3(34, 0, 29), Vector3(34, 0, 18),
		Vector3(-8, 0, -23), Vector3(-8, 0, -32), Vector3(0, 0, -32),
	]:
		CircularLaboratoryBuilder._light(root, at + Vector3.UP * 5, Color(0.48, 0.82, 0.95), 2.1, 12.5, false)
		_prop(roof, LAMP, at + Vector3.UP * 5, Vector3(1.14, 1.58, 1.14))
	for deck: Rect2i in CIRCUIT_DECKS:
		var lane := Rect2(deck)
		var center: Vector2 = lane.get_center()
		var horizontal: bool = lane.size.x >= lane.size.y
		for side: float in [-1.0, 1.0]:
			var side_offset: Vector2 = Vector2(0, lane.size.y * 0.36) if horizontal else Vector2(lane.size.x * 0.36, 0)
			var stripe := Vector3(lane.size.x - 0.25, 0.022, 0.09) if horizontal else Vector3(0.09, 0.022, lane.size.y - 0.25)
			var point: Vector2 = center + side_offset * side
			_box(root, Vector3(point.x, 0.014, point.y), stripe, mats["guide"])


static func _furnish(map: OutpostAlphaMap, roof: Node3D, rendered: bool, mats: Dictionary) -> void:
	var root: Node3D = map.geometry_root
	_machine(map, Vector3(-39, 0, 25.8), Vector3(2.55, 1.25, 1.19), CircularLaboratoryBuilder.GENERATOR, rendered)
	_machine(map, Vector3(-36, 0, 26.0), Vector3(0.92, 1.11, 0.76), CHEST, rendered)
	_machine(map, Vector3(-8, 0, 39.4), Vector3(6.4, 1.12, 1.28), CircularLaboratoryBuilder.CABINET, rendered)
	for desk: Vector3 in [Vector3(-13.15, 0, 20.5), Vector3(-1, 0, 25), Vector3(-3, 0, 20)]:
		_machine(map, desk, Vector3(3.2, 0.99, 1.25), CircularLaboratoryBuilder.CABINET, rendered)
		if rendered:
			_box(root, desk + Vector3.UP * 0.96, Vector3(3.34, 0.13, 1.37), mats["steel"])
			_prop(root, MICROSCOPE, desk + Vector3(-0.70, 1.03, 0.10), Vector3(0.53, 0.64, 0.57), -0.5)
			_prop(root, CircularLaboratoryBuilder.PANEL_MODEL, desk + Vector3(0.95, 0.99, -0.02), Vector3(0.63, 0.41, 0.56), 0.25)
	for press: Vector3 in [Vector3(-12, 0, -7), Vector3(3, 0, -13), Vector3(7, 0, -1), Vector3(-19, 0, -8.5)]:
		_machine(map, press, Vector3(2.75, 1.35, 1.9), COMPRESSOR, rendered)
		if rendered:
			_prop(root, CHEST, press + Vector3(1.45, 0, 1.3), Vector3(0.99, 1.15, 0.56), 0.2)
	for truck: Vector3 in [Vector3(26, 0, -13), Vector3(38, 0, -13), Vector3(29, 0, 0), Vector3(44.1, 0, -12.1)]:
		_machine(map, truck, Vector3(2.45, 1.42, 1.8), CircularLaboratoryBuilder.GENERATOR, rendered)
	for barrier: Vector3 in [Vector3(13, 0, -35), Vector3(43, 0, -47), Vector3(27, 0, -35), Vector3(40, 0, -42)]:
		_machine(map, barrier, Vector3(3.1, 1.10, 0.85), CircularLaboratoryBuilder.BARRIER, rendered)
	_machine(map, CONSOLE_POSITION, Vector3(1.18, 1.05, 0.75), CircularLaboratoryBuilder.CABINET, rendered)
	if not rendered:
		return
	_furnish_workstations(root, mats)
	_furnish_terminal(root, mats)
	_furnish_expedition_realism_props(root, roof, mats)
	_trace_walkways(root, mats)
	var stages: Array[Vector3] = [
		Vector3(-46, 0, 31), Vector3(-34, 0, 31), Vector3(-25, 0, 31), Vector3(-15, 0, 31),
		Vector3(-7, 0, 26), Vector3(-5, 0, 17), Vector3(-5, 0, 8), Vector3(-5, 0, -1),
		Vector3(-11, 0, -10), Vector3(4, 0, -7), Vector3(14, 0, -7), Vector3(23, 0, -7),
		Vector3(31, 0, -5), Vector3(35, 0, -16), Vector3(35, 0, -23), Vector3(36, 0, -30),
		Vector3(21, 0, -39), Vector3(35, 0, -43), Vector3(23, 0, -49), Vector3(45, 0, -41),
		Vector3(8, 0, -42), Vector3(37, 0, -54), Vector3(-9, 0, 39.8),
		Vector3(-18.5, 0, -10), Vector3(43.6, 0, -9.5),
	]
	for i: int in stages.size():
		var at: Vector3 = stages[i]
		var light_tint := Color(0.62, 0.85, 1.0)
		if i in [7, 8, 9, 10, 23]:
			light_tint = Color(1.0, 0.70, 0.45)
		elif i in [12, 13, 14, 24]:
			light_tint = Color(1.0, 0.65, 0.52)
		CircularLaboratoryBuilder._light(root, at + Vector3.UP * 5.0, light_tint, 2.3 if i < 15 else 2.85, 12.0, i % 3 == 0)
		_prop(roof, LAMP, at + Vector3.UP * 5.00, Vector3(1.14, 1.58, 1.14))
	for at: Vector3 in [Vector3(-31, 0, 31), Vector3(-5, 0, 15), Vector3(13, 0, -7), Vector3(35, 0, -20)]:
		_box(root, at + Vector3.UP * 0.022, Vector3(2.7, 0.036, 0.18), mats["paint"])
	_box(root, CORE_POSITION + Vector3.UP * 0.020, Vector3(7.5, 0.036, 7.1), mats["deck"])


static func _furnish_workstations(root: Node3D, mats: Dictionary) -> void:
	var analysis_at := Vector3(-8, 0, 39.4)
	_box(root, analysis_at + Vector3.UP * 1.12, Vector3(6.58, 0.14, 1.45), mats["steel"])
	for x: float in [-2.11, 0.0, 2.11]:
		_box(root, analysis_at + Vector3(x, 2.23, 0.60), Vector3(1.98, 1.93, 0.16), mats["steel"])
		_box(root, analysis_at + Vector3(x, 2.23, 0.49), Vector3(1.80, 1.75, 0.11), mats["panel"])
		_box(root, analysis_at + Vector3(x, 1.53, 0.42), Vector3(1.7, 0.06, 0.06), mats["guide"])
		_prop(root, MICROSCOPE, analysis_at + Vector3(x, 1.20, -0.17), Vector3(0.58, 0.72, 0.58))
	CircularLaboratoryBuilder._sign(root, "BANCADA DE ANÁLISE", analysis_at + Vector3(0, 3.35, 0.59), PI)
	CircularLaboratoryBuilder._sign(root, "INSERÇÃO  //  SETOR ÍRIS", Vector3(-41, 2.59, 24.33), 0.0)
	CircularLaboratoryBuilder._sign(root, "REDE DE ENERGIA", Vector3(-8, 2.60, -15.65), 0.0)
	CircularLaboratoryBuilder._sign(root, "ACESSOS DE SERVIÇO", Vector3(28, 4.0, -53.65), 0.0)
	for at: Vector3 in [Vector3(-34, 1.35, 25.0), Vector3(-9, 1.38, -15.31), Vector3(-6.5, 1.38, -15.31),
			Vector3(40.45, 1.42, -17.0), Vector3(46, 1.25, -53.4), Vector3(48.4, 1.25, -53.4)]:
		_prop(root, CircularLaboratoryBuilder.PANEL_MODEL, at, Vector3(0.64, 1.17, 0.50))


static func _furnish_terminal(root: Node3D, mats: Dictionary) -> void:
	var console := Node3D.new()
	console.name = "IrisTerminal"
	console.position = CONSOLE_POSITION
	root.add_child(console)
	_box(console, Vector3(0, 1.05, 0.05), Vector3(1.27, 0.13, 0.89), mats["steel"])
	_box(console, Vector3(0, 1.30, -0.23), Vector3(1.15, 0.43, 0.30), mats["steel"])
	_box(console, Vector3(0, 1.31, -0.065), Vector3(0.98, 0.30, 0.025), mats["panel"])
	_box(console, Vector3(0, 1.37, -0.048), Vector3(0.87, 0.018, 0.018), mats["guide"])
	CircularLaboratoryBuilder._sign(console, "ENERGIA DO CORE", Vector3(0, 1.245, -0.047), 0.0)
	var display := console.get_child(console.get_child_count() - 1) as Label3D
	display.pixel_size = 0.0016
	# Mastros laterais de capacitor e quadro técnico PBR no verso do console (sem peças cartunescas)
	_box(console, Vector3(-0.56, 1.56, -0.24), Vector3(0.08, 0.72, 0.08), mats["steel"])
	_box(console, Vector3(0.56, 1.56, -0.24), Vector3(0.08, 0.72, 0.08), mats["steel"])
	_box(console, Vector3(-0.56, 1.84, -0.24), Vector3(0.11, 0.14, 0.11), mats["guide"])
	_box(console, Vector3(0.56, 1.84, -0.24), Vector3(0.11, 0.14, 0.11), mats["guide"])
	_prop(console, CircularLaboratoryBuilder.PANEL_MODEL, Vector3(-0.03, 0.13, 0.22), Vector3(0.85, 0.73, 0.36))
	_box(console, Vector3(-0.34, 1.15, 0.21), Vector3(0.17, 0.085, 0.19), mats["yellow"])

	# Conduto blindado no piso interligando o Terminal Íris diretamente à base do Reator CORE
	var conduit_vec: Vector3 = CORE_POSITION - CONSOLE_POSITION
	var conduit_len: float = conduit_vec.length()
	var conduit_mid: Vector3 = (CONSOLE_POSITION + CORE_POSITION) * 0.5
	var conduit_yaw: float = atan2(conduit_vec.x, conduit_vec.z)
	var conduit_holder := Node3D.new()
	conduit_holder.name = "IrisCoreConduit"
	conduit_holder.position = Vector3(conduit_mid.x, 0.028, conduit_mid.z)
	conduit_holder.rotation.y = conduit_yaw
	root.add_child(conduit_holder)
	_box(conduit_holder, Vector3.ZERO, Vector3(0.58, 0.055, conduit_len), mats["steel"])
	var glow_strip_mat := StandardMaterial3D.new()
	glow_strip_mat.albedo_color = Color(0.16, 0.76, 0.96)
	glow_strip_mat.emission_enabled = true
	glow_strip_mat.emission = Color(0.18, 0.84, 1.0)
	glow_strip_mat.emission_energy_multiplier = 1.6
	_box(conduit_holder, Vector3(0.0, 0.032, 0.0), Vector3(0.18, 0.025, conduit_len - 0.6), glow_strip_mat)


static func _furnish_expedition_realism_props(root: Node3D, roof: Node3D, mats: Dictionary) -> void:
	## Enriquecimento PBR realista da Expedição Setor Íris (SP20): tubulações aéreas, painéis elétricos,
	## cápsulas de contenção científica, caixotes, barris e caixas de ferramentas sem obstruir rotas nem NavMesh.
	# 1) Redes aéreas de tubulação industrial PBR rentes ao teto (y = 5.75m, ocultadas junto com o teto em isométrica)
	for pipe_spec: Dictionary in [
		{"pos": Vector3(-43.0, 5.75, 25.0), "size": Vector3(6.2, 1.15, 1.6), "yaw": 0.0},
		{"pos": Vector3(-26.0, 5.75, 31.0), "size": Vector3(5.6, 1.10, 1.5), "yaw": 0.0},
		{"pos": Vector3(-11.0, 5.75, 36.5), "size": Vector3(6.8, 1.15, 1.6), "yaw": 0.0},
		{"pos": Vector3(-5.0, 5.75, 9.5), "size": Vector3(5.4, 1.10, 1.5), "yaw": PI * 0.5},
		{"pos": Vector3(-5.0, 5.75, -14.8), "size": Vector3(6.8, 1.15, 1.6), "yaw": 0.0},
		{"pos": Vector3(16.0, 5.75, -7.0), "size": Vector3(5.4, 1.10, 1.5), "yaw": 0.0},
		{"pos": Vector3(31.0, 5.75, -14.8), "size": Vector3(6.5, 1.15, 1.6), "yaw": 0.0},
		{"pos": Vector3(18.0, 5.75, -52.5), "size": Vector3(7.4, 1.25, 1.7), "yaw": 0.0},
		{"pos": Vector3(38.0, 5.75, -52.5), "size": Vector3(7.4, 1.25, 1.7), "yaw": 0.0},
	]:
		_prop(roof, PIPES_MODULAR, pipe_spec["pos"] as Vector3, pipe_spec["size"] as Vector3, float(pipe_spec["yaw"]))

	# 2) Quadros elétricos e caixas técnicas PBR encostados nas paredes (sem interferir em corredores)
	for box_spec: Dictionary in [
		{"pos": Vector3(-52.8, 0.9, 25.0), "size": Vector3(0.55, 1.35, 0.85), "yaw": PI * 0.5, "path": POWER_BOX},
		{"pos": Vector3(-46.0, 0.9, 37.2), "size": Vector3(0.85, 1.30, 0.50), "yaw": PI, "path": UTILITY_BOX},
		{"pos": Vector3(-19.2, 0.9, 35.5), "size": Vector3(0.55, 1.35, 0.85), "yaw": PI * 0.5, "path": POWER_BOX},
		{"pos": Vector3(1.2, 0.9, 35.5), "size": Vector3(0.55, 1.35, 0.85), "yaw": -PI * 0.5, "path": UTILITY_BOX},
		{"pos": Vector3(-15.2, 0.9, 2.5), "size": Vector3(0.55, 1.35, 0.85), "yaw": PI * 0.5, "path": POWER_BOX},
		{"pos": Vector3(9.2, 0.9, -14.5), "size": Vector3(0.55, 1.35, 0.85), "yaw": -PI * 0.5, "path": UTILITY_BOX},
		{"pos": Vector3(22.8, 0.9, 4.5), "size": Vector3(0.55, 1.35, 0.85), "yaw": PI * 0.5, "path": POWER_BOX},
		{"pos": Vector3(10.0, 0.9, -48.2), "size": Vector3(0.85, 1.35, 0.55), "yaw": 0.0, "path": POWER_BOX},
		{"pos": Vector3(48.8, 0.9, -33.5), "size": Vector3(0.55, 1.35, 0.85), "yaw": -PI * 0.5, "path": UTILITY_BOX},
	]:
		_prop(root, str(box_spec["path"]), box_spec["pos"] as Vector3, box_spec["size"] as Vector3, float(box_spec["yaw"]))

	# 3) Cápsulas de contenção científica, contêineres táticos, caixotes, barris e toolboxes nos cantos das salas
	for decor: Dictionary in [
		# Inserção (sala inicial)
		{"pos": Vector3(-52.2, 0.0, 36.2), "size": Vector3(1.15, 1.05, 1.15), "yaw": 0.25, "path": CRATE_WOOD},
		{"pos": Vector3(-50.7, 0.0, 36.5), "size": Vector3(0.76, 1.02, 0.76), "yaw": 0.0, "path": BARREL_PBR},
		{"pos": Vector3(-34.2, 0.0, 36.4), "size": Vector3(1.25, 1.10, 1.25), "yaw": -0.2, "path": CRATE_WOOD},
		{"pos": Vector3(-37.8, 0.96, 25.8), "size": Vector3(0.56, 0.36, 0.34), "yaw": 0.3, "path": TOOLBOX},
		# Análise (cápsulas científicas nos nichos laterais)
		{"pos": Vector3(-18.2, 0.0, 24.8), "size": Vector3(1.55, 2.55, 1.55), "yaw": 0.4, "path": SCIFI_POD},
		{"pos": Vector3(-13.8, 0.0, 17.5), "size": Vector3(1.55, 2.55, 1.55), "yaw": 0.0, "path": SCIFI_POD},
		{"pos": Vector3(-13.15, 1.03, 20.1), "size": Vector3(0.52, 0.34, 0.32), "yaw": 0.15, "path": TOOLBOX},
		# Manutenção (tambores industriais e caixotes técnicos)
		{"pos": Vector3(-14.6, 0.0, -14.5), "size": Vector3(0.76, 1.04, 0.76), "yaw": 0.0, "path": BARREL_PBR},
		{"pos": Vector3(-13.6, 0.0, -14.6), "size": Vector3(0.76, 1.04, 0.76), "yaw": 0.8, "path": BARREL_PBR},
		{"pos": Vector3(8.2, 0.0, 2.4), "size": Vector3(1.25, 1.10, 1.25), "yaw": 0.12, "path": CRATE_WOOD},
		{"pos": Vector3(-20.4, 0.0, -12.8), "size": Vector3(1.85, 1.35, 1.15), "yaw": 0.0, "path": SCIFI_CONTAINER},
		# Contenção (cápsulas biológicas e contêineres blindados)
		{"pos": Vector3(24.0, 0.0, -14.6), "size": Vector3(1.65, 2.65, 1.65), "yaw": 0.35, "path": SCIFI_POD},
		{"pos": Vector3(40.2, 0.0, -18.4), "size": Vector3(1.65, 2.65, 1.65), "yaw": -0.4, "path": SCIFI_POD},
		{"pos": Vector3(40.0, 0.0, 4.4), "size": Vector3(2.1, 1.45, 1.25), "yaw": 0.0, "path": SCIFI_CONTAINER},
		# Câmara do Reator (4 cápsulas estabilizadoras + barris + caixotes periféricos fora dos pads e rotas)
		{"pos": Vector3(10.0, 0.0, -47.2), "size": Vector3(1.70, 2.85, 1.70), "yaw": 0.65, "path": SCIFI_POD},
		{"pos": Vector3(47.8, 0.0, -47.2), "size": Vector3(1.70, 2.85, 1.70), "yaw": -0.65, "path": SCIFI_POD},
		{"pos": Vector3(10.0, 0.0, -32.8), "size": Vector3(1.30, 1.12, 1.30), "yaw": 0.20, "path": CRATE_WOOD},
		{"pos": Vector3(11.4, 0.0, -32.6), "size": Vector3(0.76, 1.04, 0.76), "yaw": 0.0, "path": BARREL_PBR},
		{"pos": Vector3(48.0, 0.0, -32.8), "size": Vector3(1.95, 1.40, 1.20), "yaw": 0.0, "path": SCIFI_CONTAINER},
	]:
		_prop(root, str(decor["path"]), decor["pos"] as Vector3, decor["size"] as Vector3, float(decor["yaw"]))

	# Moldura luminosa de emergência/status ao redor da plataforma do Reator CORE
	for side_x: float in [-3.85, 3.85]:
		_box(root, CORE_POSITION + Vector3(side_x, 0.04, 0.0), Vector3(0.14, 0.05, 7.2), mats["guide"])
	for side_z: float in [-3.65, 3.65]:
		_box(root, CORE_POSITION + Vector3(0.0, 0.04, side_z), Vector3(7.6, 0.05, 0.14), mats["guide"])


static func _trace_walkways(root: Node3D, mats: Dictionary) -> void:
	for lane: Rect2 in [
		Rect2(-46, 28.6, 26.0, 4.8), Rect2(-7.0, 4, 4.0, 13.0),
		Rect2(10, -9.0, 12.0, 4.0), Rect2(33.1, -26, 3.8, 9.0),
		Rect2(8.5, -44.7, 10.0, 5.4), Rect2(41.5, -42.7, 8.0, 5.4),
	]:
		var horizontal: bool = lane.size.x > lane.size.y
		var center := Vector3(lane.get_center().x, 0.012, lane.get_center().y)
		var edge: float = (lane.size.y if horizontal else lane.size.x) * 0.5
		var side_dir: Vector3 = Vector3.BACK if horizontal else Vector3.RIGHT
		var size := Vector3(lane.size.x, 0.009, 0.10) if horizontal else Vector3(0.10, 0.009, lane.size.y)
		for side: float in [-1.0, 1.0]:
			_box(root, center + side_dir * edge * side, size, mats["paint"])
	for gate: Vector3 in ENTRY_DOORS:
		var runs_x: bool = is_equal_approx(gate.z, 31.0) or is_equal_approx(gate.z, -7.0)
		var tangent: Vector3 = Vector3.BACK if runs_x else Vector3.RIGHT
		var size := Vector3(0.85, 0.022, 0.22) if runs_x else Vector3(0.22, 0.022, 0.85)
		for stripe: int in range(-4, 5):
			_box(root, gate + Vector3.UP * 0.021 + tangent * (stripe * 0.51), size, mats["yellow"])


static func _machine(map: OutpostAlphaMap, at: Vector3, size: Vector3, model: String, rendered: bool) -> void:
	map._add_fortress_collider(map.geometry_root, "Equipment", at + Vector3.UP * size.y * 0.5, size, OutpostAlphaMap.LAYER_COVER)
	map.static_obstacle_rects.append(Rect2(Vector2(at.x, at.z) - Vector2(size.x, size.z) * 0.5, Vector2(size.x, size.z)))
	if rendered:
		_prop(map.geometry_root, model, at, size)


static func _prop(root: Node3D, path: String, at: Vector3, size: Vector3, yaw: float = 0.0) -> void:
	if ResourceLoader.exists(path):
		CircularLaboratoryBuilder._prop(root, path, at, size, yaw)


static func _box(root: Node3D, at: Vector3, size: Vector3, mat: Material) -> void:
	CircularLaboratoryBuilder._box(root, at, size, mat)
