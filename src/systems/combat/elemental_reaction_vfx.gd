class_name ElementalReactionVFX
extends Node3D
## VFX 3D de reações elementais combinadas (SP18 — Deadzone Rogue) e construtor PBR CNC de granada elemental.
## Zero OmniLight3D: utiliza apenas anéis, fragmentos cristalinos/incandescentes e arcos voltaicos unshaded.

const REACTION_THERMAL_SHOCK: StringName = &"thermal_shock"
const REACTION_OVERLOAD: StringName = &"overload"
const REACTION_VOLTAIC_SHATTER: StringName = &"voltaic_shatter"

const COLOR_BURN := Color(1.0, 0.44, 0.12)
const COLOR_SHOCK := Color(0.28, 0.72, 1.0)
const COLOR_CRYO := Color(0.32, 0.96, 1.0)
const COLOR_FRAG := Color(1.0, 0.68, 0.18)

var reaction_id: StringName = REACTION_THERMAL_SHOCK
var _duration: float = 0.58
var _elapsed: float = 0.0
var _rings: Array[Dictionary] = []
var _shards: Array[Dictionary] = []
var _arcs: Array[Dictionary] = []


static func get_element_tint(elem_mode: int) -> Color:
	match elem_mode:
		1:
			return COLOR_BURN
		2:
			return COLOR_SHOCK
		3:
			return COLOR_CRYO
		_:
			return COLOR_FRAG


static func get_element_name(elem_mode: int) -> String:
	match elem_mode:
		1:
			return "FOGO"
		2:
			return "CHOQUE"
		3:
			return "CRIO"
		_:
			return "FRAG"


static func build_tactical_grenade_mesh(parent: Node3D, elem_mode: int = 0) -> Node3D:
	## Constrói uma granada tática PBR multi-peça (corpo serrilhado chanfrado, colar elemental, alavanca e pino).
	var rig := Node3D.new()
	rig.name = "TacticalGrenadePBR"
	parent.add_child(rig)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.16, 0.19, 0.17)
	body_mat.metallic = 0.76
	body_mat.roughness = 0.36
	body_mat.clearcoat = 0.25
	body_mat.clearcoat_roughness = 0.32

	var dark_steel := StandardMaterial3D.new()
	dark_steel.albedo_color = Color(0.11, 0.12, 0.15)
	dark_steel.metallic = 0.86
	dark_steel.roughness = 0.28

	var brass_mat := StandardMaterial3D.new()
	brass_mat.albedo_color = Color(0.76, 0.62, 0.28)
	brass_mat.metallic = 0.90
	brass_mat.roughness = 0.26

	var elem_col: Color = get_element_tint(elem_mode)
	var elem_mat := StandardMaterial3D.new()
	elem_mat.albedo_color = elem_col
	elem_mat.emission_enabled = true
	elem_mat.emission = elem_col
	elem_mat.emission_energy_multiplier = 2.4 if elem_mode != 0 else 1.25
	elem_mat.roughness = 0.22

	# Corpo principal cilíndrico chanfrado (8 lados usinados)
	var core_cyl := CylinderMesh.new()
	core_cyl.top_radius = 0.12
	core_cyl.bottom_radius = 0.12
	core_cyl.height = 0.28
	core_cyl.radial_segments = 12
	var core_mi := MeshInstance3D.new()
	core_mi.name = "GrenadeBody"
	core_mi.mesh = core_cyl
	core_mi.material_override = body_mat
	rig.add_child(core_mi)

	# Calotas superior e inferior chanfradas
	for y_dir: float in [-1.0, 1.0]:
		var cap := CylinderMesh.new()
		cap.top_radius = 0.085 if y_dir > 0.0 else 0.12
		cap.bottom_radius = 0.12 if y_dir > 0.0 else 0.085
		cap.height = 0.055
		cap.radial_segments = 12
		var cap_mi := MeshInstance3D.new()
		cap_mi.mesh = cap
		cap_mi.position = Vector3(0.0, y_dir * 0.165, 0.0)
		cap_mi.material_override = dark_steel
		rig.add_child(cap_mi)

	# 3 aletas/cintas de fragmentação CNC ao redor do corpo
	for rib_y: float in [-0.085, 0.0, 0.085]:
		var rib := CylinderMesh.new()
		rib.top_radius = 0.132
		rib.bottom_radius = 0.132
		rib.height = 0.024
		rib.radial_segments = 12
		var rib_mi := MeshInstance3D.new()
		rib_mi.mesh = rib
		rib_mi.position = Vector3(0.0, rib_y, 0.0)
		rib_mi.material_override = dark_steel
		rig.add_child(rib_mi)

	# Anel de carga elemental luminoso (dupla banda superior/inferior)
	for band_y: float in [-0.042, 0.042]:
		var band := CylinderMesh.new()
		band.top_radius = 0.128
		band.bottom_radius = 0.128
		band.height = 0.028
		band.radial_segments = 16
		var band_mi := MeshInstance3D.new()
		band_mi.name = "ElementalBand"
		band_mi.mesh = band
		band_mi.position = Vector3(0.0, band_y, 0.0)
		band_mi.material_override = elem_mat
		rig.add_child(band_mi)

	# Pescoço do fusível + alavanca de segurança + argola do pino
	var neck := CylinderMesh.new()
	neck.top_radius = 0.048
	neck.bottom_radius = 0.056
	neck.height = 0.075
	neck.radial_segments = 10
	var neck_mi := MeshInstance3D.new()
	neck_mi.mesh = neck
	neck_mi.position = Vector3(0.0, 0.225, 0.0)
	neck_mi.material_override = dark_steel
	rig.add_child(neck_mi)

	var lever := BoxMesh.new()
	lever.size = Vector3(0.036, 0.19, 0.022)
	var lever_mi := MeshInstance3D.new()
	lever_mi.mesh = lever
	lever_mi.position = Vector3(0.115, 0.115, 0.0)
	lever_mi.rotation.z = -0.24
	lever_mi.material_override = brass_mat
	rig.add_child(lever_mi)

	var pin_ring := TorusMesh.new()
	pin_ring.inner_radius = 0.024
	pin_ring.outer_radius = 0.038
	pin_ring.rings = 8
	pin_ring.ring_segments = 12
	var pin_mi := MeshInstance3D.new()
	pin_mi.mesh = pin_ring
	pin_mi.position = Vector3(-0.075, 0.235, 0.0)
	pin_mi.rotation.x = PI * 0.5
	pin_mi.material_override = brass_mat
	rig.add_child(pin_mi)

	return rig


func setup(origin: Vector3, p_reaction_id: StringName, radius: float = 4.6, chain_targets: PackedVector3Array = PackedVector3Array()) -> void:
	reaction_id = p_reaction_id
	global_position = origin
	_elapsed = 0.0
	_rings.clear()
	_shards.clear()
	_arcs.clear()

	var primary_col := COLOR_BURN
	var secondary_col := COLOR_CRYO
	match reaction_id:
		REACTION_THERMAL_SHOCK:
			primary_col = Color(1.0, 0.52, 0.16)
			secondary_col = Color(0.32, 0.96, 1.0)
			_duration = 0.62
		REACTION_OVERLOAD:
			primary_col = Color(1.0, 0.36, 0.10)
			secondary_col = Color(0.32, 0.78, 1.0)
			_duration = 0.58
		REACTION_VOLTAIC_SHATTER:
			primary_col = Color(0.34, 0.96, 1.0)
			secondary_col = Color(0.46, 0.62, 1.0)
			_duration = 0.54

	_spawn_ring(primary_col, radius, 0.16, 0.18)
	_spawn_ring(secondary_col, radius * 0.78, 0.55, 0.13)
	_spawn_shards(primary_col, secondary_col, 14)

	if reaction_id == REACTION_VOLTAIC_SHATTER:
		for target_pos: Vector3 in chain_targets:
			_spawn_lightning_arc(origin + Vector3.UP * 0.85, target_pos + Vector3.UP * 0.85, secondary_col)


func _spawn_ring(col: Color, target_radius: float, y_offset: float, tube_half: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.06, 0.82 - tube_half)
	torus.outer_radius = 0.82
	torus.rings = 10
	torus.ring_segments = 28
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(col.r, col.g, col.b, 0.92)
	var mi := MeshInstance3D.new()
	mi.mesh = torus
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(0.0, y_offset, 0.0)
	add_child(mi)
	_rings.append({"node": mi, "mat": mat, "target_scale": maxf(1.2, target_radius / 0.82)})


func _spawn_shards(col_a: Color, col_b: Color, count: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.14, 0.34, 0.14)
	for i: int in range(count):
		var col: Color = col_a if (i % 2 == 0) else col_b
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(col.r, col.g, col.b, 0.95)
		var mi := MeshInstance3D.new()
		mi.mesh = shard_mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, 0.75, 0.0)
		add_child(mi)
		var ang: float = TAU * float(i) / float(count) + rng.randf_range(-0.18, 0.18)
		var spd: float = rng.randf_range(5.5, 11.5)
		var vel := Vector3(cos(ang) * spd, rng.randf_range(2.6, 6.2), sin(ang) * spd)
		_shards.append({"node": mi, "mat": mat, "vel": vel, "spin": Vector3(rng.randf_range(-9.0, 9.0), rng.randf_range(-9.0, 9.0), rng.randf_range(-9.0, 9.0))})


func _spawn_lightning_arc(from_w: Vector3, to_w: Vector3, col: Color) -> void:
	var segs: int = 5
	var prev_local: Vector3 = to_local(from_w)
	var end_local: Vector3 = to_local(to_w)
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(col.r * 1.25, col.g * 1.25, col.b * 1.35, 0.95)
	for s: int in range(1, segs + 1):
		var frac: float = float(s) / float(segs)
		var next_local: Vector3 = prev_local.lerp(end_local, frac)
		if s < segs:
			next_local += Vector3(rng.randf_range(-0.38, 0.38), rng.randf_range(-0.28, 0.38), rng.randf_range(-0.38, 0.38))
		var diff: Vector3 = next_local - prev_local
		var seg_len: float = diff.length()
		if seg_len > 0.04:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.042
			cyl.bottom_radius = 0.042
			cyl.height = seg_len
			cyl.radial_segments = 6
			var mi := MeshInstance3D.new()
			mi.mesh = cyl
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			mi.position = (prev_local + next_local) * 0.5
			var dir_n: Vector3 = diff / seg_len
			var ref_up := Vector3.FORWARD if absf(dir_n.dot(Vector3.UP)) > 0.96 else Vector3.UP
			mi.look_at(to_global(next_local), ref_up)
			mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
			_arcs.append({"node": mi, "mat": mat})
		prev_local = next_local


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 3.0)
	var fade: float = clampf(1.0 - t, 0.0, 1.0)

	for r: Dictionary in _rings:
		var node := r["node"] as Node3D
		var mat := r["mat"] as StandardMaterial3D
		var sc: float = lerpf(0.25, float(r["target_scale"]), ease_out)
		node.scale = Vector3(sc, 1.0, sc)
		mat.albedo_color.a = fade * 0.90

	for s: Dictionary in _shards:
		var node := s["node"] as Node3D
		var mat := s["mat"] as StandardMaterial3D
		var vel: Vector3 = s["vel"]
		vel.y -= 13.5 * delta
		s["vel"] = vel
		node.position += vel * delta
		node.rotation += (s["spin"] as Vector3) * delta
		node.scale = Vector3.ONE * lerpf(1.0, 0.25, t)
		mat.albedo_color.a = fade * 0.95

	for a: Dictionary in _arcs:
		var mat := a["mat"] as StandardMaterial3D
		mat.albedo_color.a = clampf(1.0 - t * 1.55, 0.0, 1.0)

	if _elapsed >= _duration:
		queue_free()
