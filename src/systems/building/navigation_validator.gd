class_name NavigationValidator
extends Node
## Validador autoritativo de posicionamento e anti-bloqueio de rotas (DEC-011).
## Mantém um AStarGrid2D espelhado com obstáculos fixos e estruturas construídas.

const CELL_SIZE: float = 2.0
const MIN_CORE_CLEARANCE: float = 6.5
const MIN_SPAWN_CLEARANCE: float = 7.0

var _circular_bounds: bool = false
var _half_extent: float = 50.0
var _grid_dim: int = 50
var _astar: AStarGrid2D = AStarGrid2D.new()
var _static_cells: Dictionary = {} # Vector2i -> bool
var _structure_cells: Dictionary = {} # int (structure_uid) -> Array[Vector2i]


func initialize(
	static_obstacles: Array[Rect2],
	core_pos: Vector3,
	half_extent: float = 50.0,
	circular_bounds: bool = false,
	walkable_regions: Array[Rect2i] = []
) -> void:
	_half_extent = maxf(20.0, half_extent)
	_circular_bounds = circular_bounds
	_grid_dim = maxi(10, int(round((_half_extent * 2.0) / CELL_SIZE)))
	_static_cells.clear()
	_structure_cells.clear()

	_astar = AStarGrid2D.new()
	_astar.region = Rect2i(0, 0, _grid_dim, _grid_dim)
	_astar.cell_size = Vector2(CELL_SIZE, CELL_SIZE)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_EUCLIDEAN
	_astar.update()

	if not walkable_regions.is_empty():
		for x: int in _grid_dim:
			for z: int in _grid_dim:
				var cell := Vector2i(x, z)
				var world_pos: Vector3 = cell_to_world(cell)
				var point := Vector2i(floori(world_pos.x), floori(world_pos.z))
				if not walkable_regions.any(func(deck: Rect2i) -> bool: return deck.has_point(point)):
					_astar.set_point_solid(cell, true)
					_static_cells[cell] = true

	for rect: Rect2 in static_obstacles:
		var cells: Array[Vector2i] = _get_cells_for_rect(rect)
		for cell: Vector2i in cells:
			_astar.set_point_solid(cell, true)
			_static_cells[cell] = true

	# Marca o footprint físico do CORE (4m x 4m) como sólido; rotas miram células adjacentes
	var core_rect := Rect2(core_pos.x - 2.0, core_pos.z - 2.0, 4.0, 4.0)
	for cell: Vector2i in _get_cells_for_rect(core_rect):
		_astar.set_point_solid(cell, true)
		_static_cells[cell] = true


func can_place_structure(
	world_pos: Vector3,
	footprint: Vector2,
	core_pos: Vector3,
	spawn_points: Array[Vector3]
) -> Dictionary:
	# 1. Limites do mapa
	var margin_x: float = _half_extent - maxf(footprint.x * 0.5, 2.0) - 1.0
	var margin_z: float = _half_extent - maxf(footprint.y * 0.5, 2.0) - 1.0
	if absf(world_pos.x) > margin_x or absf(world_pos.z) > margin_z:
		return {"valid": false, "reason": &"out_of_bounds"}

	if _circular_bounds and Vector2(world_pos.x, world_pos.z).length() + footprint.length() * 0.5 > _half_extent - 1.2:
		return {"valid": false, "reason": &"out_of_bounds"}

	# 2. Distância mínima do CORE
	var flat_pos := Vector2(world_pos.x, world_pos.z)
	if flat_pos.distance_to(Vector2(core_pos.x, core_pos.z)) < MIN_CORE_CLEARANCE:
		return {"valid": false, "reason": &"too_close_to_core"}

	# 3. Distância mínima de spawns inimigos
	for sp: Vector3 in spawn_points:
		if flat_pos.distance_to(Vector2(sp.x, sp.z)) < MIN_SPAWN_CLEARANCE:
			return {"valid": false, "reason": &"too_close_to_spawn"}

	# 4. Sobreposição de células
	var candidate_rect := Rect2(
		world_pos.x - footprint.x * 0.5,
		world_pos.z - footprint.y * 0.5,
		footprint.x,
		footprint.y
	)
	var cells: Array[Vector2i] = _get_cells_for_rect(candidate_rect)
	if cells.is_empty():
		return {"valid": false, "reason": &"invalid_cells"}

	for cell: Vector2i in cells:
		if _astar.is_point_solid(cell):
			return {"valid": false, "reason": &"overlap"}

	# 5. Anti-bloqueio (DEC-011): testa se todos os spawns ainda chegam ao CORE
	for cell: Vector2i in cells:
		_astar.set_point_solid(cell, true)

	var all_reachable: bool = _check_all_spawns_reach_core(core_pos, spawn_points)

	for cell: Vector2i in cells:
		_astar.set_point_solid(cell, false)

	if not all_reachable:
		return {"valid": false, "reason": &"blocks_all_paths"}

	return {"valid": true, "reason": &""}


func register_structure(structure_uid: int, world_pos: Vector3, footprint: Vector2) -> void:
	var rect := Rect2(
		world_pos.x - footprint.x * 0.5,
		world_pos.z - footprint.y * 0.5,
		footprint.x,
		footprint.y
	)
	var cells: Array[Vector2i] = _get_cells_for_rect(rect)
	_structure_cells[structure_uid] = cells
	for cell: Vector2i in cells:
		_astar.set_point_solid(cell, true)


func unregister_structure(structure_uid: int) -> void:
	if not _structure_cells.has(structure_uid):
		return
	var cells: Array[Vector2i] = _structure_cells[structure_uid]
	_structure_cells.erase(structure_uid)
	for cell: Vector2i in cells:
		if not _static_cells.has(cell):
			_astar.set_point_solid(cell, false)


func get_grid_path(from_pos: Vector3, to_pos: Vector3) -> PackedVector3Array:
	var from_cell: Vector2i = _find_nearest_walkable_cell(world_to_cell(from_pos))
	var to_cell: Vector2i = _find_nearest_walkable_cell(world_to_cell(to_pos))
	var id_path: Array[Vector2i] = _astar.get_id_path(from_cell, to_cell)
	var result := PackedVector3Array()
	for c: Vector2i in id_path:
		result.append(cell_to_world(c))
	return result


func world_to_cell(world_pos: Vector3) -> Vector2i:
	var cx: int = clampi(int(floorf((world_pos.x + _half_extent) / CELL_SIZE)), 0, _grid_dim - 1)
	var cz: int = clampi(int(floorf((world_pos.z + _half_extent) / CELL_SIZE)), 0, _grid_dim - 1)
	return Vector2i(cx, cz)


func cell_to_world(cell: Vector2i) -> Vector3:
	var wx: float = -_half_extent + (float(cell.x) + 0.5) * CELL_SIZE
	var wz: float = -_half_extent + (float(cell.y) + 0.5) * CELL_SIZE
	return Vector3(wx, 0.0, wz)


func _get_cells_for_rect(rect: Rect2) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var min_x: int = clampi(int(floorf((rect.position.x + _half_extent) / CELL_SIZE)), 0, _grid_dim - 1)
	var max_x: int = clampi(int(floorf((rect.end.x - 0.01 + _half_extent) / CELL_SIZE)), 0, _grid_dim - 1)
	var min_z: int = clampi(int(floorf((rect.position.y + _half_extent) / CELL_SIZE)), 0, _grid_dim - 1)
	var max_z: int = clampi(int(floorf((rect.end.y - 0.01 + _half_extent) / CELL_SIZE)), 0, _grid_dim - 1)
	for x: int in range(min_x, max_x + 1):
		for z: int in range(min_z, max_z + 1):
			cells.append(Vector2i(x, z))
	return cells


func _check_all_spawns_reach_core(core_pos: Vector3, spawn_points: Array[Vector3]) -> bool:
	var goal_cell: Vector2i = _find_nearest_walkable_cell(world_to_cell(core_pos))
	if goal_cell.x < 0:
		return false
	for sp: Vector3 in spawn_points:
		var start_cell: Vector2i = _find_nearest_walkable_cell(world_to_cell(sp))
		if start_cell.x < 0:
			return false
		var path: Array[Vector2i] = _astar.get_id_path(start_cell, goal_cell)
		if path.is_empty():
			return false
	return true


func _find_nearest_walkable_cell(origin: Vector2i) -> Vector2i:
	if not _astar.is_point_solid(origin):
		return origin
	for radius: int in range(1, 5):
		for dx: int in range(-radius, radius + 1):
			for dz: int in range(-radius, radius + 1):
				var candidate := Vector2i(origin.x + dx, origin.y + dz)
				if candidate.x >= 0 and candidate.x < _grid_dim and candidate.y >= 0 and candidate.y < _grid_dim:
					if not _astar.is_point_solid(candidate):
						return candidate
	return Vector2i(-1, -1)
