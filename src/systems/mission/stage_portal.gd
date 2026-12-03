class_name StagePortal
extends Node3D
## Portal dimensional central para transição animada entre biomas no Modo Horda (Etapa 14).

signal portal_activated

const ACTIVATION_RADIUS: float = 3.2

var next_map_id: StringName = &"coastal_rig"
var next_map_name: String = "Estação Oceânica"
var _is_triggered: bool = false
var _is_surging: bool = false
var _activation_timer: float = 0.0
var _grace_timer: float = 0.75

var _ring_a: MeshInstance3D = null
var _ring_b: MeshInstance3D = null
var _ring_c: MeshInstance3D = null
var _core_orb: MeshInstance3D = null
var _beam_mesh: MeshInstance3D = null
var _label_3d: Label3D = null


func setup(p_pos: Vector3, p_next_map_id: StringName, p_next_map_name: String) -> void:
	position = Vector3(p_pos.x, 0.0, p_pos.z)
	next_map_id = p_next_map_id
	next_map_name = p_next_map_name
	if _label_3d != null:
		_label_3d.text = "PORTAL DE SALTO DIMENSIONAL\nENTRE PARA AVANÇAR: %s" % next_map_name.to_upper()


func _ready() -> void:
	add_to_group(&"stage_portals")
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_build_visuals()


func _build_visuals() -> void:
	# Base tecnológica octogonal industrial com pinos ciano (zero OmniLight3D)
	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 2.45
	bcyl.bottom_radius = 2.85
	bcyl.height = 0.24
	bcyl.radial_segments = 8
	base.mesh = bcyl
	base.position = Vector3(0.0, 0.12, 0.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.12, 0.15, 0.20)
	bmat.metallic = 0.84
	bmat.roughness = 0.28
	base.material_override = bmat
	add_child(base)

	var pin_mesh := BoxMesh.new()
	pin_mesh.size = Vector3(0.16, 0.14, 0.36)
	var pin_mat := StandardMaterial3D.new()
	pin_mat.albedo_color = Color(0.24, 0.92, 1.0)
	pin_mat.emission_enabled = true
	pin_mat.emission = Color(0.22, 0.88, 1.0)
	pin_mat.emission_energy_multiplier = 2.0
	for p_i: int in range(8):
		var pa: float = TAU * float(p_i) / 8.0
		var pm := MeshInstance3D.new()
		pm.mesh = pin_mesh
		pm.material_override = pin_mat
		pm.position = Vector3(sin(pa) * 2.52, 0.18, cos(pa) * 2.52)
		pm.rotation.y = pa
		add_child(pm)

	# 3 Anéis giratórios em ângulos distintos
	var ring_specs: Array[Dictionary] = [
		{"r_in": 1.65, "r_out": 1.85, "col": Color(0.18, 0.92, 1.0), "pos": Vector3(0.0, 2.25, 0.0), "rot": Vector3(0.2, 0.0, 0.0)},
		{"r_in": 1.32, "r_out": 1.48, "col": Color(0.68, 0.35, 1.0), "pos": Vector3(0.0, 2.25, 0.0), "rot": Vector3(0.55, 0.6, 0.25)},
		{"r_in": 2.15, "r_out": 2.34, "col": Color(1.0, 0.72, 0.22), "pos": Vector3(0.0, 0.22, 0.0), "rot": Vector3.ZERO},
	]
	var created_rings: Array[MeshInstance3D] = []
	for spec: Dictionary in ring_specs:
		var rm := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = float(spec["r_in"])
		torus.outer_radius = float(spec["r_out"])
		torus.rings = 16
		torus.ring_segments = 24
		rm.mesh = torus
		rm.position = spec["pos"] as Vector3
		rm.rotation = spec["rot"] as Vector3
		var rmat := StandardMaterial3D.new()
		var rc: Color = spec["col"] as Color
		rmat.albedo_color = rc
		rmat.emission_enabled = true
		rmat.emission = rc
		rmat.emission_energy_multiplier = 2.6
		rm.material_override = rmat
		add_child(rm)
		created_rings.append(rm)
	_ring_a = created_rings[0]
	_ring_b = created_rings[1]
	_ring_c = created_rings[2]

	# Vórtice luminoso central em dupla camada
	_core_orb = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.95
	sph.height = 1.90
	_core_orb.mesh = sph
	_core_orb.position = Vector3(0.0, 2.25, 0.0)
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.albedo_color = Color(0.55, 0.96, 1.0, 0.82)
	_core_orb.material_override = omat
	add_child(_core_orb)

	var outer_orb := MeshInstance3D.new()
	var osph := SphereMesh.new()
	osph.radius = 1.24
	osph.height = 2.48
	outer_orb.mesh = osph
	outer_orb.position = Vector3(0.0, 2.25, 0.0)
	var omat2 := StandardMaterial3D.new()
	omat2.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat2.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat2.albedo_color = Color(0.42, 0.65, 1.0, 0.28)
	outer_orb.material_override = omat2
	add_child(outer_orb)

	# Pilar vertical de luz orbital
	_beam_mesh = MeshInstance3D.new()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.85
	beam_cyl.bottom_radius = 1.45
	beam_cyl.height = 28.0
	_beam_mesh.mesh = beam_cyl
	_beam_mesh.position = Vector3(0.0, 14.0, 0.0)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_color = Color(0.28, 0.82, 1.0, 0.24)
	_beam_mesh.material_override = beam_mat
	add_child(_beam_mesh)

	var vortex_parts := CPUParticles3D.new()
	vortex_parts.position = Vector3(0.0, 0.35, 0.0)
	vortex_parts.amount = 26
	vortex_parts.lifetime = 1.6
	vortex_parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	vortex_parts.emission_ring_radius = 2.1
	vortex_parts.emission_ring_inner_radius = 1.4
	vortex_parts.emission_ring_height = 0.2
	vortex_parts.direction = Vector3(0.0, 1.0, 0.0)
	vortex_parts.spread = 10.0
	vortex_parts.initial_velocity_min = 2.4
	vortex_parts.initial_velocity_max = 4.2
	var pmesh := SphereMesh.new()
	pmesh.radius = 0.08
	pmesh.height = 0.16
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.albedo_color = Color(0.45, 0.94, 1.0)
	pmesh.material = pmat
	vortex_parts.mesh = pmesh
	add_child(vortex_parts)

	_label_3d = Label3D.new()
	_label_3d.position = Vector3(0.0, 4.4, 0.0)
	_label_3d.pixel_size = 0.011
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_3d.no_depth_test = true
	_label_3d.font_size = 24
	_label_3d.modulate = Color(0.42, 0.96, 1.0)
	_label_3d.text = "PORTAL DE SALTO DIMENSIONAL\nENTRE PARA AVANÇAR: %s" % next_map_name.to_upper()
	add_child(_label_3d)


func play_warp_surge() -> void:
	_is_surging = true
	AudioManager.play_sfx(&"portal_warp", 0.0)
	if is_inside_tree():
		var mw := get_tree().get_first_node_in_group(&"match_world")
		if mw != null and mw.has_method("get_local_player"):
			var lp: PlayerSoldier = mw.call("get_local_player") as PlayerSoldier
			if lp != null:
				lp.add_camera_trauma(0.20)
	if _beam_mesh != null:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_beam_mesh, "scale", Vector3(2.4, 1.3, 2.4), 0.75)
		if _core_orb != null:
			tw.tween_property(_core_orb, "scale", Vector3(2.1, 2.1, 2.1), 0.75)


func _process(delta: float) -> void:
	var spd_mult: float = 5.5 if _is_surging else 1.0
	if _ring_a != null:
		_ring_a.rotation.y += delta * 1.45 * spd_mult
		_ring_a.rotation.x += delta * 0.65 * spd_mult
	if _ring_b != null:
		_ring_b.rotation.z -= delta * 1.85 * spd_mult
		_ring_b.rotation.y -= delta * 0.80 * spd_mult
	if _ring_c != null:
		_ring_c.rotation.y += delta * 0.90 * spd_mult
	if _core_orb != null and not _is_surging:
		var pulse: float = 0.92 + 0.12 * sin(Time.get_ticks_msec() * 0.005)
		_core_orb.scale = Vector3(pulse, pulse, pulse)


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_host() or _is_triggered:
		return
	if _grace_timer > 0.0:
		_grace_timer = maxf(0.0, _grace_timer - delta)
		return

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	var alive_total: int = 0
	var inside_count: int = 0
	for node: Node in tree.get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p == null or p.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
			continue
		if p.life_state == PlayerSoldier.LifeState.ALIVE:
			alive_total += 1
			var dist_xz: float = Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length()
			if dist_xz <= ACTIVATION_RADIUS:
				inside_count += 1

	if inside_count <= 0:
		_activation_timer = maxf(0.0, _activation_timer - delta * 1.5)
		return

	if alive_total > 0 and inside_count >= alive_total:
		_is_triggered = true
		portal_activated.emit()
		return

	_activation_timer += delta
	if _activation_timer >= 1.8:
		_is_triggered = true
		portal_activated.emit()
