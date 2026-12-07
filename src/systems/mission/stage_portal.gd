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

var _ring_a: Node3D = null
var _ring_b: Node3D = null
var _ring_c: Node3D = null
var _core_orb: MeshInstance3D = null
var _vortex_disc: MeshInstance3D = null
var _vortex_mat: ShaderMaterial = null
var _beam_mesh: MeshInstance3D = null
var _label_3d: Label3D = null
var _surge_blend: float = 0.0


func setup(p_pos: Vector3, p_next_map_id: StringName, p_next_map_name: String) -> void:
	position = p_pos
	next_map_id = p_next_map_id
	next_map_name = p_next_map_name
	if _label_3d != null:
		_label_3d.text = "PORTAL DE SALTO DIMENSIONAL\nENTRE PARA AVANÇAR: %s" % next_map_name.to_upper()


func _ready() -> void:
	add_to_group(&"stage_portals")
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_build_visuals()


func _build_visuals() -> void:
	# Base octogonal PBR industrial usinada com textura metal_plate_02 + 4 pilares emissores cronológicos (zero OmniLight3D)
	var bmat: Material = AssetSwapHelper.create_pbr_texture_material(
		"res://assets/textures/pbr/metal_plate_02",
		"metal_plate_02",
		Color(0.24, 0.28, 0.34),
		0.84,
		0.34,
		Vector3(0.45, 0.45, 0.45)
	)
	var bronze_mat := StandardMaterial3D.new()
	bronze_mat.albedo_color = Color(0.68, 0.54, 0.28)
	bronze_mat.metallic = 0.90
	bronze_mat.roughness = 0.26
	bronze_mat.clearcoat_enabled = true
	bronze_mat.clearcoat = 0.22

	var dark_ring_mat := StandardMaterial3D.new()
	dark_ring_mat.albedo_color = Color(0.14, 0.17, 0.22)
	dark_ring_mat.metallic = 0.88
	dark_ring_mat.roughness = 0.30

	var cyan_em := StandardMaterial3D.new()
	cyan_em.albedo_color = Color(0.24, 0.92, 1.0)
	cyan_em.emission_enabled = true
	cyan_em.emission = Color(0.22, 0.90, 1.0)
	cyan_em.emission_energy_multiplier = 2.4

	var gold_em := StandardMaterial3D.new()
	gold_em.albedo_color = Color(1.0, 0.80, 0.30)
	gold_em.emission_enabled = true
	gold_em.emission = Color(1.0, 0.78, 0.26)
	gold_em.emission_energy_multiplier = 2.2

	var violet_em := StandardMaterial3D.new()
	violet_em.albedo_color = Color(0.66, 0.36, 1.0)
	violet_em.emission_enabled = true
	violet_em.emission = Color(0.62, 0.32, 1.0)
	violet_em.emission_energy_multiplier = 2.4

	var base := MeshInstance3D.new()
	var bcyl := CylinderMesh.new()
	bcyl.top_radius = 2.65
	bcyl.bottom_radius = 3.10
	bcyl.height = 0.28
	bcyl.radial_segments = 8
	base.mesh = bcyl
	base.position = Vector3(0.0, 0.14, 0.0)
	base.material_override = bmat
	add_child(base)

	var inner_deck := MeshInstance3D.new()
	var icyl := CylinderMesh.new()
	icyl.top_radius = 2.18
	icyl.bottom_radius = 2.25
	icyl.height = 0.10
	icyl.radial_segments = 16
	inner_deck.mesh = icyl
	inner_deck.position = Vector3(0.0, 0.30, 0.0)
	inner_deck.material_override = dark_ring_mat
	add_child(inner_deck)

	# 4 Pilares emissores inclinados + capacitores cronológicos PBR (`scifi_pod.glb`) cercando o anel
	var pod_path: String = "res://assets/models/environment/scifi_pod.glb"
	for p_i: int in range(4):
		var pa: float = TAU * float(p_i) / 4.0 + PI * 0.25
		var p_dir := Vector3(sin(pa), 0.0, cos(pa))
		var pylon := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = Vector3(0.42, 1.45, 0.52)
		pylon.mesh = pbox
		pylon.material_override = bmat
		pylon.position = p_dir * 2.55 + Vector3(0.0, 0.72, 0.0)
		pylon.rotation = Vector3(-0.22, pa, 0.0)
		add_child(pylon)

		var tip := MeshInstance3D.new()
		var tbox := BoxMesh.new()
		tbox.size = Vector3(0.18, 0.45, 0.18)
		tip.mesh = tbox
		tip.material_override = cyan_em
		tip.position = p_dir * 2.38 + Vector3(0.0, 1.38, 0.0)
		tip.rotation.y = pa
		add_child(tip)

		if p_i % 2 == 0 and ResourceLoader.exists(pod_path):
			var term_holder := Node3D.new()
			term_holder.position = p_dir * 3.15
			term_holder.rotation.y = pa + PI
			add_child(term_holder)
			AssetSwapHelper.attach_fitted_model(term_holder, pod_path, Vector3(0.95, 1.75, 0.95), true, 0.0, 0.0, false)

	# 8 Travas cronológicas luminosas no perímetro da plataforma
	var pin_mesh := BoxMesh.new()
	pin_mesh.size = Vector3(0.18, 0.12, 0.40)
	for p_i: int in range(8):
		var pa: float = TAU * float(p_i) / 8.0
		var pm := MeshInstance3D.new()
		pm.mesh = pin_mesh
		pm.material_override = cyan_em if (p_i % 2 == 0) else gold_em
		pm.position = Vector3(sin(pa) * 2.74, 0.22, cos(pa) * 2.74)
		pm.rotation.y = pa
		add_child(pm)

	# 3 Anéis giroscópicos metálicos PBR com travas cronológicas (Stargate / Máquina do Tempo)
	var ring_a_root := Node3D.new()
	ring_a_root.name = "ChronoRingOuter"
	ring_a_root.position = Vector3(0.0, 2.35, 0.0)
	add_child(ring_a_root)
	var torus_a := TorusMesh.new()
	torus_a.inner_radius = 1.72
	torus_a.outer_radius = 2.02
	torus_a.rings = 56
	torus_a.ring_segments = 18
	var ma := MeshInstance3D.new()
	ma.mesh = torus_a
	ma.rotation.x = PI * 0.5
	ma.material_override = dark_ring_mat
	ring_a_root.add_child(ma)
	var chev_mesh := BoxMesh.new()
	chev_mesh.size = Vector3(0.18, 0.24, 0.34)
	for ci: int in range(8):
		var ca: float = TAU * float(ci) / 8.0
		var ch := MeshInstance3D.new()
		ch.mesh = chev_mesh
		ch.material_override = cyan_em if (ci % 2 == 0) else gold_em
		ch.position = Vector3(cos(ca) * 1.92, sin(ca) * 1.92, 0.0)
		ch.rotation.z = ca
		ring_a_root.add_child(ch)
	_ring_a = ring_a_root

	var ring_b_root := Node3D.new()
	ring_b_root.name = "ChronoRingBronze"
	ring_b_root.position = Vector3(0.0, 2.35, 0.0)
	ring_b_root.rotation = Vector3(0.28, 0.45, 0.18)
	add_child(ring_b_root)
	var torus_b := TorusMesh.new()
	torus_b.inner_radius = 1.44
	torus_b.outer_radius = 1.62
	torus_b.rings = 52
	torus_b.ring_segments = 16
	var mb := MeshInstance3D.new()
	mb.mesh = torus_b
	mb.material_override = bronze_mat
	ring_b_root.add_child(mb)
	for bi: int in range(6):
		var ba: float = TAU * float(bi) / 6.0
		var tick := MeshInstance3D.new()
		tick.mesh = chev_mesh
		tick.scale = Vector3(0.65, 0.55, 0.65)
		tick.material_override = violet_em
		tick.position = Vector3(cos(ba) * 1.53, 0.0, sin(ba) * 1.53)
		tick.rotation.y = -ba
		ring_b_root.add_child(tick)
	_ring_b = ring_b_root

	var ring_c_root := Node3D.new()
	ring_c_root.name = "ChronoRingBase"
	ring_c_root.position = Vector3(0.0, 0.36, 0.0)
	add_child(ring_c_root)
	var torus_c := TorusMesh.new()
	torus_c.inner_radius = 2.02
	torus_c.outer_radius = 2.20
	torus_c.rings = 52
	torus_c.ring_segments = 16
	var mc := MeshInstance3D.new()
	mc.mesh = torus_c
	mc.material_override = gold_em
	ring_c_root.add_child(mc)
	_ring_c = ring_c_root

	# Horizonte de Eventos Cronológico com Shader GLSL Espiral (`chrono_vortex.gdshader`)
	_vortex_disc = MeshInstance3D.new()
	_vortex_disc.name = "ChronoEventHorizon"
	var vquad := QuadMesh.new()
	vquad.size = Vector2(3.55, 3.55)
	_vortex_disc.mesh = vquad
	_vortex_disc.position = Vector3(0.0, 2.35, 0.0)
	_vortex_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var v_shader := load("res://assets/shaders/chrono_vortex.gdshader") as Shader
	if v_shader != null:
		_vortex_mat = ShaderMaterial.new()
		_vortex_mat.shader = v_shader
		_vortex_mat.set_shader_parameter("surge", 0.0)
		_vortex_disc.material_override = _vortex_mat
	add_child(_vortex_disc)

	# Disco cruzado perpendicular para leitura volumétrica 360° em FPS e Isométrica
	var vortex_cross := MeshInstance3D.new()
	vortex_cross.mesh = vquad
	vortex_cross.position = Vector3(0.0, 2.35, 0.0)
	vortex_cross.rotation.y = PI * 0.5
	vortex_cross.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _vortex_mat != null:
		vortex_cross.material_override = _vortex_mat
	add_child(vortex_cross)

	# Núcleo de singularidade central
	_core_orb = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.42
	sph.height = 0.84
	_core_orb.mesh = sph
	_core_orb.position = Vector3(0.0, 2.35, 0.0)
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	omat.albedo_color = Color(0.85, 0.96, 1.0, 0.92)
	_core_orb.material_override = omat
	add_child(_core_orb)

	# Pilar vertical cronológico sutil
	_beam_mesh = MeshInstance3D.new()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.45
	beam_cyl.bottom_radius = 1.25
	beam_cyl.height = 24.0
	_beam_mesh.mesh = beam_cyl
	_beam_mesh.position = Vector3(0.0, 12.0, 0.0)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	beam_mat.albedo_color = Color(0.24, 0.84, 1.0, 0.22)
	_beam_mesh.material_override = beam_mat
	add_child(_beam_mesh)

	var vortex_parts := CPUParticles3D.new()
	vortex_parts.position = Vector3(0.0, 0.38, 0.0)
	vortex_parts.amount = 36
	vortex_parts.lifetime = 1.6
	vortex_parts.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	vortex_parts.emission_ring_radius = 2.35
	vortex_parts.emission_ring_inner_radius = 1.45
	vortex_parts.emission_ring_height = 0.25
	vortex_parts.direction = Vector3(0.0, 1.0, 0.0)
	vortex_parts.spread = 14.0
	vortex_parts.initial_velocity_min = 2.2
	vortex_parts.initial_velocity_max = 4.5
	vortex_parts.orbit_velocity_min = 0.55
	vortex_parts.orbit_velocity_max = 1.15
	var pmesh := PrismMesh.new()
	pmesh.size = Vector3(0.11, 0.22, 0.11)
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.albedo_color = Color(0.45, 0.94, 1.0)
	pmesh.material = pmat
	vortex_parts.mesh = pmesh
	add_child(vortex_parts)

	_label_3d = Label3D.new()
	_label_3d.position = Vector3(0.0, 4.75, 0.0)
	_label_3d.pixel_size = 0.011
	_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label_3d.no_depth_test = true
	_label_3d.font_size = 24
	_label_3d.modulate = Color(0.42, 0.96, 1.0)
	_label_3d.text = "PORTAL CRONOLÓGICO\nENTRE PARA SALTAR: %s" % next_map_name.to_upper()
	add_child(_label_3d)


func play_warp_surge() -> void:
	_is_surging = true
	AudioManager.play_sfx(&"portal_warp", 0.0)
	if is_inside_tree():
		var mw := get_tree().get_first_node_in_group(&"match_world")
		if mw != null and mw.has_method("get_local_player"):
			var lp: PlayerSoldier = mw.call("get_local_player") as PlayerSoldier
			if lp != null:
				lp.add_camera_trauma(0.42)
	if _beam_mesh != null:
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_beam_mesh, "scale", Vector3(2.8, 1.4, 2.8), 0.95)
		if _core_orb != null:
			tw.tween_property(_core_orb, "scale", Vector3(3.4, 3.4, 3.4), 0.95)
		if _vortex_disc != null:
			tw.tween_property(_vortex_disc, "scale", Vector3(1.55, 1.55, 1.55), 0.95)


func _process(delta: float) -> void:
	_surge_blend = lerpf(_surge_blend, 1.0 if _is_surging else 0.0, minf(1.0, delta * 3.5))
	if _vortex_mat != null:
		_vortex_mat.set_shader_parameter("surge", _surge_blend)
	var spd_mult: float = lerpf(1.0, 6.8, _surge_blend)
	if _ring_a != null:
		_ring_a.rotation.y += delta * 0.95 * spd_mult
		_ring_a.rotation.z += delta * 0.42 * spd_mult
	if _ring_b != null:
		_ring_b.rotation.z -= delta * 1.95 * spd_mult
		_ring_b.rotation.x += delta * 1.15 * spd_mult
	if _ring_c != null:
		_ring_c.rotation.y -= delta * 0.85 * spd_mult
	if _core_orb != null and not _is_surging:
		var pulse: float = 0.90 + 0.16 * sin(Time.get_ticks_msec() * 0.006)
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
			if dist_xz <= ACTIVATION_RADIUS and absf(p.global_position.y - global_position.y) <= 2.0:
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
