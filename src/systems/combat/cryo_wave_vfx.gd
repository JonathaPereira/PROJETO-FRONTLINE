class_name CryoWaveVFX
extends Node3D
## Onda criogênica 3D limpa (Etapa 15): 1 anel translúcido rente ao chão, 5 cristais focados e feixes finos sem OmniLight piscante.

var _elapsed: float = 0.0
var _duration: float = 0.36
var _target_radius: float = 12.0
var _outer_ring: MeshInstance3D = null
var _outer_mat: StandardMaterial3D = null
var _spikes: Array[Dictionary] = []
var _beams: Array[Dictionary] = []


func setup(origin: Vector3, radius: float, target_positions: Array[Vector3] = []) -> void:
	global_position = origin
	_target_radius = maxf(2.0, radius)
	if DisplayServer.get_name().to_lower().contains("headless"):
		_duration = 0.05
		return

	# 1. Anel único fino e translúcido rente ao solo (sem poluição visual)
	_outer_ring = MeshInstance3D.new()
	var t1 := TorusMesh.new()
	t1.inner_radius = 0.92
	t1.outer_radius = 1.0
	_outer_ring.mesh = t1
	_outer_ring.position = Vector3(0.0, 0.10, 0.0)
	_outer_mat = StandardMaterial3D.new()
	_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_outer_mat.albedo_color = Color(0.32, 0.90, 1.0, 0.42)
	_outer_ring.material_override = _outer_mat
	add_child(_outer_ring)

	# 2. 5 Cristais menores concentrados próximos ao emissor / alvos
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crystal_mat.albedo_color = Color(0.62, 0.95, 1.0, 0.78)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.28, 0.85, 1.0)
	crystal_mat.emission_energy_multiplier = 1.6
	crystal_mat.roughness = 0.18

	var spike_mesh := PrismMesh.new()
	spike_mesh.size = Vector3(0.24, 0.72, 0.24)
	var cube_mesh := BoxMesh.new()
	cube_mesh.size = Vector3(0.20, 0.20, 0.20)

	for i: int in range(5):
		var ang: float = (TAU * float(i) / 5.0) + randf_range(-0.18, 0.18)
		var r_pos: float = minf(2.8, _target_radius * 0.22)
		if i < target_positions.size():
			var rel_t: Vector3 = target_positions[i] - origin
			var spike := MeshInstance3D.new()
			spike.mesh = spike_mesh if i % 2 == 0 else cube_mesh
			spike.material_override = crystal_mat
			spike.position = Vector3(rel_t.x * 0.88, 0.12, rel_t.z * 0.88)
			spike.rotation = Vector3(randf_range(-0.22, 0.22), ang, randf_range(-0.22, 0.22))
			spike.scale = Vector3(0.18, 0.18, 0.18)
			add_child(spike)
			_spikes.append({
				"node": spike,
				"base_pos": spike.position,
				"dir": Vector3(cos(ang), 0.25, sin(ang)).normalized(),
				"is_cube": (i % 2 != 0),
				"mat": crystal_mat,
			})
		else:
			var spike := MeshInstance3D.new()
			spike.mesh = spike_mesh if i % 2 == 0 else cube_mesh
			spike.material_override = crystal_mat
			spike.position = Vector3(cos(ang) * r_pos, 0.12, sin(ang) * r_pos)
			spike.rotation = Vector3(randf_range(-0.22, 0.22), ang, randf_range(-0.22, 0.22))
			spike.scale = Vector3(0.18, 0.18, 0.18)
			add_child(spike)
			_spikes.append({
				"node": spike,
				"base_pos": spike.position,
				"dir": Vector3(cos(ang), 0.25, sin(ang)).normalized(),
				"is_cube": (i % 2 != 0),
				"mat": crystal_mat,
			})

	# 3. Raios finos e nítidos de gelo conectando o emissor a cada alvo congelado
	var beam_core_mat := StandardMaterial3D.new()
	beam_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_core_mat.albedo_color = Color(0.92, 0.99, 1.0, 0.86)

	var beam_glow_mat := StandardMaterial3D.new()
	beam_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_glow_mat.albedo_color = Color(0.24, 0.88, 1.0, 0.32)

	var start_local := Vector3(0.0, 1.35, 0.0)
	for tgt_w: Vector3 in target_positions:
		var end_local: Vector3 = (tgt_w - origin) + Vector3(0.0, 0.9, 0.0)
		var seg: Vector3 = end_local - start_local
		var dist: float = seg.length()
		if dist < 0.3:
			continue
		var holder := Node3D.new()
		holder.position = (start_local + end_local) * 0.5
		add_child(holder)
		var up_axis: Vector3 = seg / dist
		var ref_up := Vector3.UP if absf(up_axis.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
		holder.look_at(origin + end_local, ref_up)

		var core := MeshInstance3D.new()
		var c_mesh := CylinderMesh.new()
		c_mesh.top_radius = 0.032
		c_mesh.bottom_radius = 0.045
		c_mesh.height = dist
		core.mesh = c_mesh
		core.rotation.x = PI * 0.5
		core.material_override = beam_core_mat
		holder.add_child(core)

		var aura := MeshInstance3D.new()
		var a_mesh := CylinderMesh.new()
		a_mesh.top_radius = 0.070
		a_mesh.bottom_radius = 0.085
		a_mesh.height = dist
		aura.mesh = a_mesh
		aura.rotation.x = PI * 0.5
		aura.material_override = beam_glow_mat
		holder.add_child(aura)

		_beams.append({"node": holder, "core_mat": beam_core_mat, "glow_mat": beam_glow_mat})


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(0.01, _duration), 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 2.2)

	if _outer_ring != null:
		var rs: float = lerpf(1.0, _target_radius * 0.96, ease_out)
		_outer_ring.scale = Vector3(rs, 0.14, rs)
	if _outer_mat != null:
		_outer_mat.albedo_color.a = (1.0 - t) * 0.42

	for sp: Dictionary in _spikes:
		var n := sp["node"] as Node3D
		var base_p: Vector3 = sp["base_pos"]
		var d: Vector3 = sp["dir"]
		var is_c: bool = bool(sp["is_cube"])
		var mat := sp["mat"] as StandardMaterial3D
		if is_c:
			n.position = base_p + d * (ease_out * 1.1)
			n.rotation.y += delta * 4.2
			n.scale = Vector3.ONE * lerpf(0.62, 0.22, t)
		else:
			var grow: float = sin(minf(t * 2.0, 1.0) * PI * 0.5)
			n.position = base_p + Vector3(d.x * ease_out * 0.7, grow * 0.30, d.z * ease_out * 0.7)
			n.scale = Vector3(0.62, maxf(0.15, grow * 0.62 * (1.0 - t * 0.60)), 0.62)
		if mat != null:
			mat.albedo_color.a = (1.0 - t) * 0.78

	for bm: Dictionary in _beams:
		var bn := bm["node"] as Node3D
		var pulse: float = maxf(0.15, 1.0 - t * 1.2)
		bn.scale = Vector3(pulse, pulse, 1.0)
		var cmat := bm["core_mat"] as StandardMaterial3D
		var gmat := bm["glow_mat"] as StandardMaterial3D
		if cmat != null:
			cmat.albedo_color.a = (1.0 - t) * 0.86
		if gmat != null:
			gmat.albedo_color.a = (1.0 - t) * 0.32

	if _elapsed >= _duration:
		queue_free()
