class_name WaterVolume
extends Area3D
## Volume modular e reutilizável de água realista (Area3D + CollisionShape3D + superfície PBR).
## Expõe get_surface_y(), emite sinais e notifica jogadores/inimigos ao entrar e sair da água.

signal body_entered_water(body: Node3D, surface_y: float)
signal body_exited_water(body: Node3D)

const REALISTIC_WATER_SHADER: Shader = preload("res://assets/shaders/realistic_water.gdshader")

@export var volume_size: Vector3 = Vector3(36.0, 2.25, 36.0)
@export var surface_offset_y: float = 0.0
@export var is_circular_visual: bool = false
@export var outer_radius: float = 18.0
@export var inner_island_radius: float = 0.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var surface_mesh: MeshInstance3D = $SurfaceMesh

var _water_mat: ShaderMaterial = null
var _bodies_inside: Array[Node3D] = []


func _ready() -> void:
	add_to_group(&"water_volumes")
	collision_layer = 0
	collision_mask = (1 << 2) | (1 << 3) # layer 3 (player) + layer 4 (enemy)
	monitoring = true
	monitorable = false

	_rebuild_geometry()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func configure_volume(center_pos: Vector3, p_size: Vector3, p_circular: bool = false, p_outer_r: float = 18.0, p_inner_r: float = 0.0) -> void:
	position = center_pos
	volume_size = p_size
	is_circular_visual = p_circular
	outer_radius = p_outer_r
	inner_island_radius = p_inner_r
	if is_inside_tree():
		_rebuild_geometry()


func get_surface_y() -> float:
	return global_position.y + volume_size.y * 0.5 + surface_offset_y


func get_bottom_y() -> float:
	return global_position.y - volume_size.y * 0.5


func contains_world_point(world_pos: Vector3) -> bool:
	var local_p: Vector3 = to_local(world_pos)
	var half: Vector3 = volume_size * 0.5
	if local_p.y > half.y + surface_offset_y or local_p.y < -half.y - 0.4:
		return false
	if is_circular_visual:
		var r2: float = local_p.x * local_p.x + local_p.z * local_p.z
		return r2 <= outer_radius * outer_radius and r2 >= maxf(0.0, inner_island_radius - 0.6) * maxf(0.0, inner_island_radius - 0.6)
	return absf(local_p.x) <= half.x and absf(local_p.z) <= half.z


func _rebuild_geometry() -> void:
	if collision_shape != null:
		if is_circular_visual:
			var cyl := CylinderShape3D.new()
			cyl.radius = outer_radius
			cyl.height = volume_size.y
			collision_shape.shape = cyl
		else:
			var bx := BoxShape3D.new()
			bx.size = volume_size
			collision_shape.shape = bx
		collision_shape.position = Vector3.ZERO

	if surface_mesh == null:
		return
	if DisplayServer.get_name().to_lower().contains("headless"):
		surface_mesh.visible = false
		return

	surface_mesh.visible = true
	surface_mesh.position = Vector3(0.0, volume_size.y * 0.5 + surface_offset_y, 0.0)
	surface_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if is_circular_visual:
		surface_mesh.mesh = _build_ring_water_mesh(maxf(0.0, inner_island_radius - 1.4), outer_radius + 1.2, 72, 18)
	else:
		var pm := PlaneMesh.new()
		pm.size = Vector2(volume_size.x, volume_size.z)
		pm.subdivide_width = 56
		pm.subdivide_depth = 56
		surface_mesh.mesh = pm

	_water_mat = ShaderMaterial.new()
	_water_mat.shader = REALISTIC_WATER_SHADER
	surface_mesh.material_override = _water_mat


func _build_ring_water_mesh(r_in: float, r_out: float, angular_segs: int, radial_segs: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ri: int in range(radial_segs):
		var t0: float = float(ri) / float(radial_segs)
		var t1: float = float(ri + 1) / float(radial_segs)
		var rad0: float = lerpf(r_in, r_out, t0)
		var rad1: float = lerpf(r_in, r_out, t1)
		for ai: int in range(angular_segs):
			var a0: float = TAU * float(ai) / float(angular_segs)
			var a1: float = TAU * float(ai + 1) / float(angular_segs)
			var p00 := Vector3(cos(a0) * rad0, 0.0, sin(a0) * rad0)
			var p10 := Vector3(cos(a0) * rad1, 0.0, sin(a0) * rad1)
			var p11 := Vector3(cos(a1) * rad1, 0.0, sin(a1) * rad1)
			var p01 := Vector3(cos(a1) * rad0, 0.0, sin(a1) * rad0)

			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(ai) / float(angular_segs), t0))
			st.add_vertex(p00)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(ai + 1) / float(angular_segs), t1))
			st.add_vertex(p11)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(ai) / float(angular_segs), t1))
			st.add_vertex(p10)

			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(ai) / float(angular_segs), t0))
			st.add_vertex(p00)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(ai + 1) / float(angular_segs), t0))
			st.add_vertex(p01)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(float(ai + 1) / float(angular_segs), t1))
			st.add_vertex(p11)
	return st.commit()


func _on_body_entered(body: Node3D) -> void:
	if body == null or _bodies_inside.has(body):
		return
	_bodies_inside.append(body)
	var sy: float = get_surface_y()
	if body.has_method(&"enter_water"):
		body.call(&"enter_water", sy, self)
	body_entered_water.emit(body, sy)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		AudioManager.play_water_splash(body.global_position, true)


func _on_body_exited(body: Node3D) -> void:
	if body == null:
		return
	_bodies_inside.erase(body)
	if body.has_method(&"exit_water"):
		body.call(&"exit_water", self)
	body_exited_water.emit(body)
	if not DisplayServer.get_name().to_lower().contains("headless"):
		AudioManager.play_water_splash(body.global_position, false)
