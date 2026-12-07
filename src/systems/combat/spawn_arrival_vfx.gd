class_name SpawnArrivalVFX
extends Node3D
## Efeitos diegéticos de entrada de inimigos (SP13):
## TUNNEL_BREACH (fenda com poeira), DROP_POD (cápsula orbital PBR com queda, cratera e onda de choque),
## BUNKER_GATE (vapor pressurizado para interiores) e BOSS_IMPACT (chegada sísmica do Colosso).
## Estritamente ZERO OmniLight3D.

enum EntryMode {
	TUNNEL_BREACH = 0,
	DROP_POD = 1,
	BUNKER_GATE = 2,
	BOSS_IMPACT = 3,
	TEMPORAL_RIFT = 4,
}

const DROP_POD_DURATION: float = 0.55
const DROP_POD_STAY_TIME: float = 6.2
const RIFT_OPEN_TIME: float = 0.66

var mode: int = EntryMode.TUNNEL_BREACH
var _elapsed: float = 0.0
var _landed: bool = false
var _pod_root: Node3D = null
var _landing_ring: MeshInstance3D = null
var _shock_ring: MeshInstance3D = null
var _scorch_decal: MeshInstance3D = null
var _trail_particles: CPUParticles3D = null
var _dust_particles: CPUParticles3D = null
var _total_lifetime: float = 1.6
var _rift: Node3D


func setup(world_pos: Vector3, entry_mode: int, _enemy_id: StringName = &"") -> void:
	global_position = Vector3(world_pos.x, maxf(0.0, world_pos.y), world_pos.z)
	mode = entry_mode
	if DisplayServer.get_name().to_lower().contains("headless"):
		queue_free()
		return

	match mode:
		EntryMode.DROP_POD:
			_total_lifetime = DROP_POD_DURATION + DROP_POD_STAY_TIME
			_build_drop_pod_visuals()
		EntryMode.BOSS_IMPACT:
			_total_lifetime = 2.8
			_build_boss_impact_visuals()
		EntryMode.BUNKER_GATE:
			_total_lifetime = 1.8
			_build_bunker_gate_visuals()
		EntryMode.TEMPORAL_RIFT:
			_total_lifetime = 1.42
			_build_rift()
		_:
			_total_lifetime = 1.4
			_build_tunnel_breach_visuals()


func _build_tunnel_breach_visuals() -> void:
	_dust_particles = _make_dust_burst(24, 0.85, Color(0.36, 0.31, 0.27, 0.72), 2.6, 5.0, 0.22)
	add_child(_dust_particles)
	_dust_particles.emitting = true

	_shock_ring = _make_flat_shock_ring(2.6, Color(1.0, 0.44, 0.16, 0.65))
	add_child(_shock_ring)


func _build_rift() -> void:
	_rift = Node3D.new()
	_rift.position.y = 1.36
	add_child(_rift)
	var spine := PackedVector2Array([Vector2(-0.06, -1.32), Vector2(0.21, -0.89), Vector2(-0.26, -0.34),
		Vector2(0.13, 0.16), Vector2(-0.17, 0.58), Vector2(0.11, 1.32)])
	for layer: int in 3:
		var mesh := ImmediateMesh.new()
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		material.albedo_color = [Color(0.32, 0.13, 1.0, 0.33), Color(0.27, 0.57, 1.0, 0.65), Color(0.82, 0.96, 1.0, 0.96)][layer]
		mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
		for index: int in spine.size():
			var point: Vector2 = spine[index]
			var width: float = maxf(0.014, sin(PI * index / (spine.size() - 1))) * [0.45, 0.19, 0.066][layer]
			mesh.surface_add_vertex(Vector3(point.x - width, point.y, layer * 0.008))
			mesh.surface_add_vertex(Vector3(point.x + width, point.y, layer * 0.008))
		mesh.surface_end()
		var strip := MeshInstance3D.new()
		strip.mesh = mesh
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_rift.add_child(strip)
	_shock_ring = _make_flat_shock_ring(1.45, Color(0.35, 0.63, 1.0, 0.62))
	add_child(_shock_ring)
	AudioManager.play_sfx_3d(&"portal_warp", global_position, 0.03)


func _build_bunker_gate_visuals() -> void:
	_dust_particles = _make_dust_burst(28, 1.1, Color(0.76, 0.84, 0.90, 0.56), 2.2, 4.4, 0.30)
	add_child(_dust_particles)
	_dust_particles.emitting = true

	_shock_ring = _make_flat_shock_ring(2.8, Color(0.45, 0.85, 1.0, 0.55))
	add_child(_shock_ring)


func _build_boss_impact_visuals() -> void:
	_scorch_decal = _make_scorch_decal(4.4)
	add_child(_scorch_decal)
	_dust_particles = _make_dust_burst(46, 1.5, Color(0.42, 0.29, 0.22, 0.82), 4.2, 8.8, 0.38)
	add_child(_dust_particles)
	_dust_particles.emitting = true

	_shock_ring = _make_flat_shock_ring(4.8, Color(1.0, 0.32, 0.12, 0.85))
	add_child(_shock_ring)
	AudioManager.play_explosion_at(global_position + Vector3.UP * 0.5, 9.0)


func _build_drop_pod_visuals() -> void:
	# Retícula plana de aviso orbital no piso durante a descida
	_landing_ring = _make_flat_shock_ring(3.2, Color(1.0, 0.36, 0.12, 0.78))
	add_child(_landing_ring)

	# Cápsula orbital militar PBR (sem sobreposição de malhas / sem z-fighting)
	_pod_root = Node3D.new()
	_pod_root.name = "OrbitalDropPod"
	_pod_root.position = Vector3(0.0, 26.0, 0.0)
	add_child(_pod_root)

	var hull_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/blue_metal_plate",
		"blue_metal_plate",
		Color(0.24, 0.27, 0.31),
		0.78,
		0.38,
		Vector3(1.6, 1.6, 1.6)
	)
	var plate_mat: StandardMaterial3D = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.16, 0.18, 0.21),
		0.84,
		0.34,
		Vector3(2.0, 2.0, 2.0)
	)
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.10, 0.11, 0.13)
	trim_mat.metallic = 0.86
	trim_mat.roughness = 0.32

	var hazard_mat := StandardMaterial3D.new()
	hazard_mat.albedo_color = Color(0.68, 0.36, 0.08)
	hazard_mat.metallic = 0.35
	hazard_mat.roughness = 0.50

	var glow_mat := StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.54, 0.18)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.44, 0.10)
	glow_mat.emission_energy_multiplier = 2.8
	glow_mat.roughness = 0.25

	# 1. Escudo térmico cônico inferior que crava no piso
	var heatshield := MeshInstance3D.new()
	var hs_m := CylinderMesh.new()
	hs_m.top_radius = 0.88
	hs_m.bottom_radius = 0.52
	hs_m.height = 0.54
	hs_m.radial_segments = 24
	heatshield.mesh = hs_m
	heatshield.position = Vector3(0.0, 0.27, 0.0)
	heatshield.material_override = trim_mat
	_pod_root.add_child(heatshield)

	# 2. Fuselagem blindada principal chanfrada (8 lados usinados)
	var fuselage := MeshInstance3D.new()
	var fus_m := CylinderMesh.new()
	fus_m.top_radius = 0.82
	fus_m.bottom_radius = 0.90
	fus_m.height = 1.52
	fus_m.radial_segments = 8
	fuselage.mesh = fus_m
	fuselage.position = Vector3(0.0, 1.28, 0.0)
	fuselage.material_override = hull_mat
	_pod_root.add_child(fuselage)

	# 3. Faixa industrial de identificação tática
	var collar := MeshInstance3D.new()
	var col_m := CylinderMesh.new()
	col_m.top_radius = 0.865
	col_m.bottom_radius = 0.875
	col_m.height = 0.18
	col_m.radial_segments = 8
	collar.mesh = col_m
	collar.position = Vector3(0.0, 1.72, 0.0)
	collar.material_override = hazard_mat
	_pod_root.add_child(collar)

	# 4. Carenagem superior com retro-propulsor rebaixado
	var cap := MeshInstance3D.new()
	var cap_m := CylinderMesh.new()
	cap_m.top_radius = 0.48
	cap_m.bottom_radius = 0.84
	cap_m.height = 0.54
	cap_m.radial_segments = 24
	cap.mesh = cap_m
	cap.position = Vector3(0.0, 2.30, 0.0)
	cap.material_override = plate_mat
	_pod_root.add_child(cap)

	var nozzle := MeshInstance3D.new()
	var noz_m := CylinderMesh.new()
	noz_m.top_radius = 0.36
	noz_m.bottom_radius = 0.42
	noz_m.height = 0.14
	noz_m.radial_segments = 20
	nozzle.mesh = noz_m
	nozzle.position = Vector3(0.0, 2.58, 0.0)
	nozzle.material_override = trim_mat
	_pod_root.add_child(nozzle)

	var core_vent := MeshInstance3D.new()
	var vent_m := CylinderMesh.new()
	vent_m.top_radius = 0.28
	vent_m.bottom_radius = 0.28
	vent_m.height = 0.05
	vent_m.radial_segments = 18
	core_vent.mesh = vent_m
	core_vent.position = Vector3(0.0, 2.63, 0.0)
	core_vent.material_override = glow_mat
	_pod_root.add_child(core_vent)

	# 5. Quatro aletas estabilizadoras CNC + sapatas hidráulicas de pouso
	var fin_mesh: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(0.16, 1.38, 0.42), 0.03)
	var leg_mesh: ArrayMesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(0.22, 0.62, 0.24), 0.03)
	for i: int in range(4):
		var ang: float = TAU * float(i) / 4.0 + PI * 0.25
		var dir_v := Vector3(cos(ang), 0.0, sin(ang))

		var fin := MeshInstance3D.new()
		fin.mesh = fin_mesh
		fin.position = dir_v * 0.88 + Vector3(0.0, 1.34, 0.0)
		fin.rotation.y = -ang + PI * 0.5
		fin.material_override = plate_mat
		_pod_root.add_child(fin)

		var leg := MeshInstance3D.new()
		leg.mesh = leg_mesh
		leg.position = dir_v * 0.94 + Vector3(0.0, 0.28, 0.0)
		leg.rotation.y = -ang + PI * 0.5
		leg.rotation.x = 0.42
		leg.material_override = trim_mat
		_pod_root.add_child(leg)

		var slit := MeshInstance3D.new()
		slit.mesh = FPSViewmodelBuilder.make_beveled_box_mesh(Vector3(0.08, 0.36, 0.06), 0.015)
		slit.position = dir_v * 0.88 + Vector3(0.0, 1.98, 0.0)
		slit.rotation.y = -ang + PI * 0.5
		slit.material_override = glow_mat
		_pod_root.add_child(slit)

	_trail_particles = _make_dust_burst(28, 0.62, Color(1.0, 0.58, 0.22, 0.78), 1.8, 4.0, 0.22)
	_trail_particles.one_shot = false
	_trail_particles.position = Vector3(0.0, 2.68, 0.0)
	_trail_particles.direction = Vector3(0.0, 1.0, 0.0)
	_trail_particles.emitting = true
	_pod_root.add_child(_trail_particles)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _total_lifetime:
		queue_free()
		return
	if _rift != null:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if camera != null:
			var look := Vector3(camera.global_position.x, _rift.global_position.y, camera.global_position.z)
			if _rift.global_position.distance_squared_to(look) > 0.001:
				_rift.look_at(look)
		var opening: float = smoothstep(0.0, RIFT_OPEN_TIME, _elapsed) * (1.0 - smoothstep(0.83, _total_lifetime, _elapsed))
		_rift.scale = Vector3(maxf(0.012, opening * (1.0 + 0.12 * sin(_elapsed * 34.0))), maxf(0.012, opening), 1.0)

	if mode == EntryMode.DROP_POD and _pod_root != null:
		if not _landed:
			var t: float = clampf(_elapsed / DROP_POD_DURATION, 0.0, 1.0)
			var ease_y: float = 1.0 - pow(1.0 - t, 2.2)
			_pod_root.position.y = lerpf(26.0, 0.0, ease_y)
			_pod_root.rotation.y = lerpf(0.0, PI * 0.35, t)
			if t >= 1.0:
				_on_drop_pod_landed()
		else:
			var stay_t: float = _elapsed - DROP_POD_DURATION
			if stay_t > DROP_POD_STAY_TIME - 1.2:
				var sink: float = clampf((stay_t - (DROP_POD_STAY_TIME - 1.2)) / 1.2, 0.0, 1.0)
				_pod_root.position.y = lerpf(0.0, -2.8, sink)
			if _shock_ring != null:
				var s_t: float = clampf(stay_t / 0.52, 0.0, 1.0)
				_shock_ring.scale = Vector3.ONE * lerpf(0.75, 2.45, s_t)
				var sm := _shock_ring.material_override as StandardMaterial3D
				if sm != null:
					sm.albedo_color.a = (1.0 - s_t) * 0.78
	elif _shock_ring != null:
		var max_t: float = 0.72 if mode == EntryMode.BOSS_IMPACT else 0.52
		var s_t: float = clampf(_elapsed / max_t, 0.0, 1.0)
		var max_sc: float = 2.6 if mode == EntryMode.BOSS_IMPACT else 1.85
		_shock_ring.scale = Vector3.ONE * lerpf(0.65, max_sc, s_t)
		var sm := _shock_ring.material_override as StandardMaterial3D
		if sm != null:
			sm.albedo_color.a = (1.0 - s_t) * 0.72


func _on_drop_pod_landed() -> void:
	_landed = true
	_pod_root.position.y = 0.0
	if _landing_ring != null:
		_landing_ring.visible = false
	if _trail_particles != null:
		_trail_particles.emitting = false
	_scorch_decal = _make_scorch_decal(3.4)
	add_child(_scorch_decal)
	_dust_particles = _make_dust_burst(36, 1.15, Color(0.42, 0.36, 0.30, 0.78), 3.4, 6.8, 0.30)
	add_child(_dust_particles)
	_dust_particles.emitting = true
	_shock_ring = _make_flat_shock_ring(3.6, Color(1.0, 0.54, 0.22, 0.78))
	add_child(_shock_ring)
	AudioManager.play_explosion_at(global_position + Vector3.UP * 0.4, 6.0)


func force_landed_preview() -> void:
	if mode == EntryMode.DROP_POD and _pod_root != null and not _landed:
		_elapsed = DROP_POD_DURATION + 0.14
		_on_drop_pod_landed()
		if _shock_ring != null:
			_shock_ring.scale = Vector3.ONE * 1.45
			var sm := _shock_ring.material_override as StandardMaterial3D
			if sm != null:
				sm.albedo_color.a = 0.52


func _make_flat_shock_ring(radius: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.64, 0.76, 0.86, 0.94, 1.0])
	grad.colors = PackedColorArray([
		Color(col.r, col.g, col.b, 0.0),
		Color(col.r, col.g, col.b, 0.0),
		Color(col.r, col.g, col.b, 0.28),
		Color(col.r, col.g, col.b, 0.95),
		Color(col.r, col.g, col.b, 0.20),
		Color(col.r, col.g, col.b, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.mesh = q
	mi.material_override = mat
	mi.rotation_degrees.x = -90.0
	mi.position = Vector3(0.0, 0.055, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_scorch_decal(radius: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(radius * 2.0, radius * 2.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.025, 0.02, 0.018, 0.88),
		Color(0.055, 0.042, 0.032, 0.62),
		Color(0.10, 0.075, 0.055, 0.22),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 128
	tex.height = 128
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.96
	mat.metallic = 0.0
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mi.mesh = q
	mi.material_override = mat
	mi.rotation_degrees.x = -90.0
	mi.position = Vector3(0.0, 0.04, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _make_dust_burst(
	count: int, lifetime_s: float, col: Color, vel_min: float, vel_max: float, radius: float
) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = count
	p.lifetime = lifetime_s
	p.position = Vector3(0.0, 0.25, 0.0)
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 68.0
	p.gravity = Vector3(0.0, -4.8, 0.0)
	p.initial_velocity_min = vel_min
	p.initial_velocity_max = vel_max
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 10
	mesh.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	mesh.material = mat
	p.mesh = mesh
	return p
