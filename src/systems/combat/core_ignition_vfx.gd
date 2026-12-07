class_name CoreIgnitionVFX
extends Node3D
## Sequência visual cinematográfica de energização e ignição do CORE (SP20).
## Zero OmniLight3D: utiliza feixes aditivos, anéis de onda de choque e faíscas ionizadas.

var _mode: StringName = &"burst"
var _elapsed: float = 0.0
var _duration: float = 1.85

# Modo Burst (ignição explosiva do CORE)
var _pillar_inner: MeshInstance3D = null
var _pillar_outer: MeshInstance3D = null
var _pillar_inner_mat: StandardMaterial3D = null
var _pillar_outer_mat: StandardMaterial3D = null
var _rings: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []

# Modo Tether (feixe vivo do Terminal Íris -> CORE enquanto segura [E])
var _tether_beam: MeshInstance3D = null
var _tether_mat: StandardMaterial3D = null
var _charge_ring: MeshInstance3D = null
var _charge_ring_mat: StandardMaterial3D = null
var _charge_progress: float = 0.0


func setup_charge_tether(from_pos: Vector3, to_pos: Vector3) -> void:
	_mode = &"tether"
	var a: Vector3 = from_pos + Vector3(0.0, 1.38, 0.0)
	var b: Vector3 = to_pos + Vector3(0.0, 2.25, 0.0)
	var diff: Vector3 = b - a
	var length: float = maxf(0.5, diff.length())

	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.09
	cyl.bottom_radius = 0.14
	cyl.height = length
	cyl.radial_segments = 16
	_tether_mat = StandardMaterial3D.new()
	_tether_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tether_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tether_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_tether_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tether_mat.albedo_color = Color(0.24, 0.94, 1.0, 0.0)

	_tether_beam = MeshInstance3D.new()
	_tether_beam.name = "CoreChargeBeam"
	_tether_beam.mesh = cyl
	_tether_beam.material_override = _tether_mat
	_tether_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tether_beam)
	_tether_beam.global_position = (a + b) * 0.5
	var dir_n: Vector3 = diff / length
	var ref_up := Vector3.FORWARD if absf(dir_n.dot(Vector3.UP)) > 0.96 else Vector3.UP
	_tether_beam.look_at(b, ref_up)
	_tether_beam.rotate_object_local(Vector3.RIGHT, PI * 0.5)

	var torus := TorusMesh.new()
	torus.inner_radius = 1.98
	torus.outer_radius = 2.12
	torus.rings = 56
	torus.ring_segments = 16
	_charge_ring_mat = StandardMaterial3D.new()
	_charge_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_charge_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_charge_ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_charge_ring_mat.albedo_color = Color(0.32, 0.96, 1.0, 0.0)
	_charge_ring = MeshInstance3D.new()
	_charge_ring.name = "CoreChargeClimbRing"
	_charge_ring.mesh = torus
	_charge_ring.material_override = _charge_ring_mat
	_charge_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_charge_ring)
	_charge_ring.global_position = to_pos + Vector3(0.0, 0.4, 0.0)
	visible = false


func set_charge_progress(p: float, core_pos: Vector3) -> void:
	_charge_progress = clampf(p, 0.0, 1.0)
	visible = _charge_progress > 0.01
	if not visible:
		return
	var pulse: float = 0.85 + 0.30 * sin(Time.get_ticks_msec() * 0.025)
	if _tether_beam != null and _tether_mat != null:
		var r_sc: float = lerpf(0.35, 1.85, _charge_progress) * pulse
		_tether_beam.scale = Vector3(r_sc, 1.0, r_sc)
		var c: Color = Color(0.24, 0.92, 1.0).lerp(Color(1.0, 0.86, 0.36), _charge_progress * 0.65)
		_tether_mat.albedo_color = Color(c.r, c.g, c.b, lerpf(0.22, 0.92, _charge_progress))
	if _charge_ring != null and _charge_ring_mat != null:
		_charge_ring.global_position = core_pos + Vector3(0.0, lerpf(0.35, 3.85, _charge_progress), 0.0)
		var ring_sc: float = lerpf(1.25, 0.72, _charge_progress) * pulse
		_charge_ring.scale = Vector3(ring_sc, 1.0, ring_sc)
		_charge_ring_mat.albedo_color = Color(0.36, 0.98, 1.0, lerpf(0.25, 0.95, _charge_progress))


func setup_ignition_burst(core_pos: Vector3) -> void:
	_mode = &"burst"
	_elapsed = 0.0
	_duration = 1.85
	global_position = core_pos
	_rings.clear()
	_sparks.clear()

	# 1) Pilar vertical de ignição (núcleo branco-ciano esguio + bainha de plasma translúcida)
	var inner_cyl := CylinderMesh.new()
	inner_cyl.top_radius = 0.42
	inner_cyl.bottom_radius = 0.72
	inner_cyl.height = 14.0
	inner_cyl.radial_segments = 48
	_pillar_inner_mat = StandardMaterial3D.new()
	_pillar_inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pillar_inner_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pillar_inner_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pillar_inner_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pillar_inner_mat.albedo_color = Color(0.86, 0.98, 1.0, 0.85)
	_pillar_inner = MeshInstance3D.new()
	_pillar_inner.name = "IgnitionPillarInner"
	_pillar_inner.mesh = inner_cyl
	_pillar_inner.material_override = _pillar_inner_mat
	_pillar_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar_inner.position = Vector3(0.0, 7.0, 0.0)
	add_child(_pillar_inner)

	var outer_cyl := CylinderMesh.new()
	outer_cyl.top_radius = 1.05
	outer_cyl.bottom_radius = 1.55
	outer_cyl.height = 14.0
	outer_cyl.radial_segments = 48
	_pillar_outer_mat = StandardMaterial3D.new()
	_pillar_outer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pillar_outer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pillar_outer_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pillar_outer_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_pillar_outer_mat.albedo_color = Color(0.18, 0.84, 1.0, 0.28)
	_pillar_outer = MeshInstance3D.new()
	_pillar_outer.name = "IgnitionPillarOuter"
	_pillar_outer.mesh = outer_cyl
	_pillar_outer.material_override = _pillar_outer_mat
	_pillar_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pillar_outer.position = Vector3(0.0, 7.0, 0.0)
	add_child(_pillar_outer)

	# 2) 3 ondas de choque radiais circulares de alta resolução (64 segmentos) varrendo a sala do reator
	var ring_defs: Array[Dictionary] = [
		{"col": Color(0.28, 0.94, 1.0), "delay": 0.0, "max_r": 18.0, "y": 0.22},
		{"col": Color(1.0, 0.80, 0.28), "delay": 0.14, "max_r": 14.5, "y": 1.05},
		{"col": Color(0.42, 0.90, 1.0), "delay": 0.28, "max_r": 12.0, "y": 2.45},
	]
	for rd: Dictionary in ring_defs:
		var t_mesh := TorusMesh.new()
		t_mesh.inner_radius = 0.945
		t_mesh.outer_radius = 1.0
		t_mesh.rings = 64
		t_mesh.ring_segments = 16
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var rc: Color = rd["col"] as Color
		rmat.albedo_color = Color(rc.r, rc.g, rc.b, 0.0)
		var rmi := MeshInstance3D.new()
		rmi.mesh = t_mesh
		rmi.material_override = rmat
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rmi.position = Vector3(0.0, float(rd["y"]), 0.0)
		add_child(rmi)
		_rings.append({"node": rmi, "mat": rmat, "delay": float(rd["delay"]), "max_r": float(rd["max_r"])})

	# 3) 32 fagulhas ionizadas ascendendo e irradiando do núcleo
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var sp_mesh := PrismMesh.new()
	sp_mesh.size = Vector3(0.14, 0.42, 0.14)
	for i: int in range(32):
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var c: Color = Color(0.32, 0.96, 1.0) if (i % 3 != 0) else Color(1.0, 0.84, 0.34)
		smat.albedo_color = Color(c.r, c.g, c.b, 0.95)
		var smi := MeshInstance3D.new()
		smi.mesh = sp_mesh
		smi.material_override = smat
		smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang: float = TAU * float(i) / 32.0 + rng.randf_range(-0.12, 0.12)
		smi.position = Vector3(cos(ang) * 1.15, rng.randf_range(0.6, 2.6), sin(ang) * 1.15)
		add_child(smi)
		var spd: float = rng.randf_range(5.5, 13.0)
		_sparks.append({
			"node": smi,
			"mat": smat,
			"vel": Vector3(cos(ang) * spd, rng.randf_range(3.5, 9.5), sin(ang) * spd),
			"spin": Vector3(rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0), rng.randf_range(-8.0, 8.0)),
		})


func _process(delta: float) -> void:
	if _mode != &"burst":
		return
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)

	if _pillar_inner != null and _pillar_inner_mat != null:
		var in_sc: float = lerpf(1.65, 0.08, ease_out)
		_pillar_inner.scale = Vector3(in_sc, 1.0, in_sc)
		_pillar_inner_mat.albedo_color.a = clampf(1.0 - t * 1.25, 0.0, 0.95)
	if _pillar_outer != null and _pillar_outer_mat != null:
		var out_sc: float = lerpf(0.65, 2.25, ease_out)
		_pillar_outer.scale = Vector3(out_sc, 1.0, out_sc)
		_pillar_outer_mat.albedo_color.a = clampf((1.0 - t) * 0.32, 0.0, 0.32)

	for r: Dictionary in _rings:
		var local_t: float = clampf((_elapsed - float(r["delay"])) / (_duration - float(r["delay"])), 0.0, 1.0)
		var rn := r["node"] as Node3D
		var rm := r["mat"] as StandardMaterial3D
		if local_t <= 0.0:
			rm.albedo_color.a = 0.0
			continue
		var r_ease: float = 1.0 - pow(1.0 - local_t, 3.0)
		var sc: float = lerpf(1.2, float(r["max_r"]), r_ease)
		rn.scale = Vector3(sc, lerpf(1.35, 0.32, local_t), sc)
		rm.albedo_color.a = clampf((1.0 - local_t) * 0.78, 0.0, 0.78)

	for s: Dictionary in _sparks:
		var sn := s["node"] as Node3D
		var sm := s["mat"] as StandardMaterial3D
		var v: Vector3 = s["vel"] as Vector3
		v.y -= 7.5 * delta
		s["vel"] = v
		sn.position += v * delta
		sn.rotation += (s["spin"] as Vector3) * delta
		sn.scale = Vector3.ONE * lerpf(1.15, 0.15, t)
		sm.albedo_color.a = clampf((1.0 - t) * 0.95, 0.0, 0.95)

	if _elapsed >= _duration:
		queue_free()
