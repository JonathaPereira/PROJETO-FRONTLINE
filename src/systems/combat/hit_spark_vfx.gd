class_name HitSparkVFX
extends Node3D
## Faíscas rápidas e leves para impacto de projéteis em inimigos e coberturas.

var _elapsed: float = 0.0
var _duration: float = 0.18
var _particles: Array[Dictionary] = []


func setup(world_pos: Vector3, spark_color: Color = Color(1.0, 0.82, 0.35, 1.0), count: int = 5) -> void:
	global_position = world_pos
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = spark_color

	var box := BoxMesh.new()
	box.size = Vector3(0.08, 0.08, 0.22)

	for _i: int in range(count):
		var m := MeshInstance3D.new()
		m.mesh = box
		m.material_override = mat
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.1), randf_range(-1.0, 1.0)).normalized()
		if absf(dir.dot(Vector3.UP)) > 0.98:
			dir = Vector3(0.3, 0.95, 0.0).normalized()
		add_child(m)
		if m.is_inside_tree():
			m.look_at(m.global_position + dir, Vector3.UP)
		_particles.append({"node": m, "vel": dir * randf_range(4.5, 9.5)})


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	for p: Dictionary in _particles:
		var node := p["node"] as Node3D
		var vel: Vector3 = p["vel"]
		node.position += vel * delta
		node.scale = Vector3.ONE * (1.0 - t)
	if _elapsed >= _duration:
		queue_free()
