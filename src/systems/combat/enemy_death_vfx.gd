class_name EnemyDeathVFX
extends Node3D
## Efeitos visuais diferenciados de colapso/explosão por categoria de inimigo (Etapa 12).

var _elapsed: float = 0.0
var _duration: float = 0.55
var _fragments: Array[Dictionary] = []
var _gravity: float = 16.0


func setup(world_pos: Vector3, enemy_id: StringName, local_player: PlayerSoldier = null) -> void:
	global_position = world_pos + Vector3(0.0, 0.75, 0.0)
	if DisplayServer.get_name().to_lower().contains("headless"):
		_duration = 0.05
		return

	var frag_count: int = 8
	var frag_color := Color(1.0, 0.55, 0.18)
	var frag_size: float = 0.16
	var frag_speed_min: float = 4.0
	var frag_speed_max: float = 9.0
	var blast_radius: float = 0.0
	var blast_color := Color(1.0, 0.45, 0.15, 0.65)
	var blast_duration: float = 0.30

	match enemy_id:
		&"enemy_saboteur":
			frag_count = 11
			frag_color = Color(0.76, 0.44, 1.0)
			blast_radius = 2.1
			blast_color = Color(0.74, 0.37, 1.0, 0.65)
		&"enemy_leaper":
			frag_count = 9
			frag_color = Color(1.0, 0.31, 0.12)
			frag_speed_max = 12.0
			blast_radius = 1.55
			blast_color = Color(1.0, 0.28, 0.13, 0.66)
		&"enemy_shieldbearer":
			frag_count = 13
			frag_size = 0.25
			frag_color = Color(0.67, 0.78, 0.87)
			blast_radius = 2.65
			blast_color = Color(0.51, 0.73, 0.85, 0.59)
		&"enemy_runner":
			frag_count = 10
			frag_color = Color(0.32, 1.0, 0.36)
			frag_size = 0.14
			frag_speed_min = 5.5
			frag_speed_max = 11.5
			blast_radius = 1.6
			blast_color = Color(0.28, 0.95, 0.34, 0.60)
			blast_duration = 0.24
		&"enemy_artillery":
			frag_count = 10
			frag_color = Color(0.92, 0.32, 1.0)
			frag_size = 0.18
			frag_speed_min = 4.0
			frag_speed_max = 8.5
			blast_radius = 2.2
			blast_color = Color(0.76, 0.24, 1.0, 0.68)
			blast_duration = 0.32
		&"enemy_support":
			frag_count = 14
			frag_color = Color(0.38, 0.86, 1.0)
			frag_size = 0.16
			frag_speed_min = 6.0
			frag_speed_max = 12.5
			blast_radius = 3.0
			blast_color = Color(0.45, 0.58, 1.0, 0.72)
			blast_duration = 0.36
			_gravity = 6.0
		&"enemy_brute":
			frag_count = 14
			frag_color = Color(1.0, 0.58, 0.14)
			frag_size = 0.26
			frag_speed_min = 5.0
			frag_speed_max = 10.5
			blast_radius = 3.5
			blast_color = Color(1.0, 0.48, 0.12, 0.78)
			blast_duration = 0.44
			if local_player != null and local_player.global_position.distance_to(world_pos) <= 20.0:
				local_player.add_camera_trauma(0.14)
		&"enemy_boss":
			_duration = 0.95
			frag_count = 24
			frag_color = Color(1.0, 0.26, 0.12)
			frag_size = 0.38
			frag_speed_min = 7.0
			frag_speed_max = 16.0
			blast_radius = 7.5
			blast_color = Color(1.0, 0.18, 0.10, 0.88)
			blast_duration = 0.62
			if local_player != null:
				local_player.add_camera_trauma(0.42)
			AudioManager.play_sfx_3d(&"explosion", world_pos, 0.04)
		_:
			frag_count = 8
			frag_color = Color(1.0, 0.52, 0.18)
			frag_size = 0.15
			blast_radius = 1.15
			blast_color = Color(1.0, 0.45, 0.16, 0.50)
			blast_duration = 0.20

	var parent_fx: Node = get_parent()
	if blast_radius > 0.1 and parent_fx != null:
		var vfx := ExplosionVFX.new()
		parent_fx.add_child(vfx)
		vfx.setup(world_pos, blast_radius, blast_color, blast_duration)
		if enemy_id == &"enemy_boss":
			_spawn_boss_secondary_wave(parent_fx, world_pos)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = frag_color
	var mesh := BoxMesh.new()
	mesh.size = Vector3(frag_size, frag_size, frag_size * 1.4)

	for _i: int in range(frag_count):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		var dir := Vector3(randf_range(-1.0, 1.0), randf_range(0.35, 1.35), randf_range(-1.0, 1.0)).normalized()
		mi.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), 0.0)
		add_child(mi)
		_fragments.append({
			"node": mi,
			"vel": dir * randf_range(frag_speed_min, frag_speed_max),
		})


func _spawn_boss_secondary_wave(parent_fx: Node, world_pos: Vector3) -> void:
	await get_tree().create_timer(0.22).timeout
	if not is_instance_valid(parent_fx) or not parent_fx.is_inside_tree():
		return
	var vfx2 := ExplosionVFX.new()
	parent_fx.add_child(vfx2)
	vfx2.setup(world_pos + Vector3(0.0, 0.4, 0.0), 5.2, Color(1.0, 0.72, 0.20, 0.84), 0.48)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	for f: Dictionary in _fragments:
		var n := f["node"] as Node3D
		var vel: Vector3 = f["vel"]
		vel.y -= _gravity * delta
		f["vel"] = vel
		n.position += vel * delta
		if n.position.y < -0.65:
			n.position.y = -0.65
			vel.y = absf(vel.y) * 0.25
			f["vel"] = vel
		n.rotation.x += delta * 6.0
		n.rotation.y += delta * 5.0
		n.scale = Vector3.ONE * maxf(0.01, 1.0 - t)
	if _elapsed >= _duration:
		queue_free()
