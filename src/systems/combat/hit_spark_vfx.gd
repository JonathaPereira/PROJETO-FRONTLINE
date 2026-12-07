class_name HitSparkVFX
extends Node3D
## Faíscas balísticas direcionais e estilhaços de carapaça/blindagem conforme material atingido (SP16.2).
## Estritamente ZERO OmniLight3D.

var hit_kind: StringName = &"spark"
var impact_normal: Vector3 = Vector3.UP
var _elapsed: float = 0.0
var _duration: float = 0.28
var _particles: Array[Dictionary] = []


func setup(
	world_pos: Vector3,
	spark_color: Color = Color(1.0, 0.82, 0.35, 1.0),
	count: int = 12,
	normal_dir: Vector3 = Vector3.UP,
	material_kind: StringName = &"spark"
) -> void:
	global_position = world_pos
	hit_kind = material_kind
	impact_normal = normal_dir.normalized() if normal_dir.length_squared() > 0.001 else Vector3.UP

	_duration = 0.34 if hit_kind in [&"chitin", &"armor", &"critical"] else 0.24

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(
		minf(2.6, spark_color.r * 1.80),
		minf(2.3, spark_color.g * 1.70),
		minf(1.6, spark_color.b * 1.45),
		1.0
	)

	var streak := BoxMesh.new()
	streak.size = Vector3(0.013, 0.013, 0.46 if hit_kind == &"critical" else 0.38)

	# 1. Faíscas direcionais projetadas no hemisfério da normal de impacto
	for _i: int in range(count):
		var m := MeshInstance3D.new()
		m.mesh = streak
		m.material_override = mat
		var rand_spread := Vector3(randf_range(-0.85, 0.85), randf_range(-0.45, 0.95), randf_range(-0.85, 0.85))
		var dir: Vector3 = (impact_normal * 1.25 + rand_spread).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector3.UP
		add_child(m)
		if m.is_inside_tree() and absf(dir.dot(Vector3.UP)) < 0.97:
			m.look_at(m.global_position + dir, Vector3.UP)
		var spd: float = randf_range(8.5, 16.5) if hit_kind in [&"armor", &"critical"] else randf_range(6.0, 12.5)
		_particles.append({"node": m, "vel": dir * spd, "shard": false, "spin": Vector3.ZERO})

	# 2. Estilhaços físicos 3D de carapaça (chitin) ou blindagem metálica (armor/critical)
	var shard_count: int = 0
	var shard_mat: StandardMaterial3D = null
	if hit_kind == &"chitin":
		shard_count = 6
		shard_mat = StandardMaterial3D.new()
		shard_mat.albedo_color = Color(0.06, 0.07, 0.09)
		shard_mat.metallic = 0.35
		shard_mat.roughness = 0.22
		shard_mat.clearcoat_enabled = true
		shard_mat.clearcoat = 0.80
	elif hit_kind == &"armor" or hit_kind == &"metal":
		shard_count = 5
		shard_mat = StandardMaterial3D.new()
		shard_mat.albedo_color = Color(0.62, 0.68, 0.76)
		shard_mat.metallic = 0.90
		shard_mat.roughness = 0.24
	elif hit_kind == &"critical":
		shard_count = 7
		shard_mat = StandardMaterial3D.new()
		shard_mat.albedo_color = Color(1.0, 0.56, 0.14)
		shard_mat.emission_enabled = true
		shard_mat.emission = Color(1.0, 0.45, 0.10)
		shard_mat.emission_energy_multiplier = 2.0
		shard_mat.roughness = 0.28
	elif hit_kind in [&"concrete", &"dirt"]:
		shard_count = 4
		shard_mat = StandardMaterial3D.new()
		shard_mat.albedo_color = Color(0.42, 0.39, 0.35)
		shard_mat.roughness = 0.92

	if shard_count > 0 and shard_mat != null:
		var shard_mesh := BoxMesh.new()
		shard_mesh.size = Vector3(0.085, 0.032, 0.115)
		for _s: int in range(shard_count):
			var sm := MeshInstance3D.new()
			sm.mesh = shard_mesh
			sm.material_override = shard_mat
			var s_dir: Vector3 = (impact_normal * 1.15 + Vector3(randf_range(-0.9, 0.9), randf_range(0.15, 1.1), randf_range(-0.9, 0.9))).normalized()
			add_child(sm)
			sm.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
			_particles.append({
				"node": sm,
				"vel": s_dir * randf_range(4.2, 8.8),
				"shard": true,
				"spin": Vector3(randf_range(-16.0, 16.0), randf_range(-16.0, 16.0), randf_range(-16.0, 16.0)),
			})


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	for p: Dictionary in _particles:
		var node := p["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var vel: Vector3 = p["vel"]
		vel.y -= 15.5 * delta
		p["vel"] = vel
		node.position += vel * delta
		if bool(p.get("shard", false)):
			var spin: Vector3 = p["spin"]
			node.rotation += spin * delta
			var sh_sc: float = maxf(0.15, 1.0 - t * 0.82)
			node.scale = Vector3.ONE * sh_sc
		else:
			if node.is_inside_tree() and vel.length_squared() > 0.05:
				var up_ref: Vector3 = Vector3.UP if absf(vel.normalized().dot(Vector3.UP)) < 0.96 else Vector3.RIGHT
				node.look_at(node.global_position + vel.normalized(), up_ref)
			var sc: float = 1.0 - t * 0.78
			node.scale = Vector3(sc, sc, lerpf(1.25, 0.35, t))
	if _elapsed >= _duration:
		queue_free()
