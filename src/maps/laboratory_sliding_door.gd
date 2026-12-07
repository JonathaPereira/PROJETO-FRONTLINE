class_name LaboratorySlidingDoor
extends Node3D

const WIDTH: float = 4.8
const HEIGHT: float = 3.9
const HOLD_OPEN: float = 0.85

var access_enabled: bool = true:
	set(value):
		if value == access_enabled:
			return
		access_enabled = value
		for indicator: MeshInstance3D in _access_indicators:
			indicator.material_override = _ready_material if value else _locked_material
var open_requested: bool = false
var opening: float = 0.0
var _vacant_time: float = 0.0
var _panels: Array[AnimatableBody3D] = []
var _detector: Area3D
var _access_indicators: Array[MeshInstance3D] = []
var _ready_material: Material
var _locked_material: Material


func setup(panel_material: Material, trim: Material, rendered: bool) -> void:
	for side: float in [-1.0, 1.0]:
		var panel := AnimatableBody3D.new()
		panel.name = "LeftLeaf" if side < 0.0 else "RightLeaf"
		panel.collision_layer = 2
		panel.collision_mask = 0
		panel.sync_to_physics = false
		panel.position = Vector3(side * WIDTH * 0.25, HEIGHT * 0.5, 0.0)
		add_child(panel)
		_panels.append(panel)
		var shape := BoxShape3D.new()
		shape.size = Vector3(WIDTH * 0.5 - 0.015, HEIGHT - 0.05, 0.23)
		var collider := CollisionShape3D.new()
		collider.shape = shape
		panel.add_child(collider)
		if rendered:
			_plate(panel, shape.size, Vector3.ZERO, panel_material)
			for face: float in [-0.137, 0.137]:
				_plate(panel, Vector3(WIDTH * 0.46, 0.12, 0.055), Vector3(0.0, -0.34, face), trim)
				_plate(panel, Vector3(0.09, 0.82, 0.055), Vector3(-side * 0.88, 0.34, face), trim)
	_detector = Area3D.new()
	_detector.name = "Approach"
	_detector.collision_layer = 0
	_detector.collision_mask = 4 | 8
	_detector.monitorable = false
	_detector.position.y = 1.75
	var shape := BoxShape3D.new()
	shape.size = Vector3(WIDTH + 1.05, 3.5, 10.4)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	_detector.add_child(collider)
	add_child(_detector)


func add_access_indicators(ready_material: Material, locked_material: Material) -> void:
	_ready_material = ready_material
	_locked_material = locked_material
	for side: float in [-1.0, 1.0]:
		var indicator: MeshInstance3D = _plate(self, Vector3(0.34, 0.16, 0.07),
			Vector3(2.08 * side, 2.63, 0.39 * side), ready_material if access_enabled else locked_material)
		_access_indicators.append(indicator)


func _physics_process(delta: float) -> void:
	if _detector == null:
		return
	if NetworkManager.is_host():
		if access_enabled and _detector.has_overlapping_bodies():
			_vacant_time = 0.0
			if not open_requested:
				_set_open.rpc(true)
		elif open_requested:
			_vacant_time += delta
			if _vacant_time >= HOLD_OPEN:
				_set_open.rpc(false)
	var next: float = move_toward(opening, 1.0 if open_requested else 0.0, delta * 2.9)
	if is_equal_approx(next, opening):
		return
	opening = next
	var offset: float = WIDTH * 0.25 + (WIDTH * 0.5 + 0.10) * smoothstep(0.0, 1.0, opening)
	_panels[0].position.x = -offset
	_panels[1].position.x = offset


@rpc("authority", "call_local", "reliable")
func _set_open(value: bool) -> void:
	open_requested = value


func _plate(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> MeshInstance3D:
	var plate := MeshInstance3D.new()
	var metal := BoxMesh.new()
	metal.size = size
	plate.mesh = metal
	plate.position = at
	plate.material_override = material
	parent.add_child(plate)
	return plate
