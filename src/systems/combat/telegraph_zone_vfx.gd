class_name TelegraphZoneVFX
extends Node3D
## Indicador de área telegrafada no chão para ataques especiais do Chefe.
## Mostra anel de perímetro e disco preenchido crescendo até o impacto.

var _duration: float = 1.6
var _elapsed: float = 0.0
var _tint: Color
var _radius: float = 4.2
var _inner_disc: MeshInstance3D = null
var _leap: bool = false


func setup(center_pos: Vector3, radius: float, duration: float, tint: Color = Color(1.0, 0.28, 0.16), leap: bool = false) -> void:
	global_position = center_pos + Vector3.UP * 0.065
	_tint = tint
	_leap = leap
	_radius = radius
	_duration = maxf(0.15, duration)
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	_build_meshes()


func _build_meshes() -> void:
	var outer_ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.2, _radius - (0.075 if _leap else 0.16))
	torus.outer_radius = _radius
	if _leap:
		torus.rings = 32
		torus.ring_segments = 8
	outer_ring.mesh = torus
	outer_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(_tint, 0.92)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	outer_ring.material_override = ring_mat
	add_child(outer_ring)

	_inner_disc = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = _radius
	cyl.bottom_radius = _radius
	cyl.height = 0.04
	_inner_disc.mesh = cyl
	_inner_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_inner_disc.scale = Vector3(0.05, 1.0, 0.05)
	var disc_mat := StandardMaterial3D.new()
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.albedo_color = Color(_tint, 0.18 if _leap else 0.28)
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_inner_disc.material_override = disc_mat
	add_child(_inner_disc)


func _process(delta: float) -> void:
	_elapsed += delta
	var progress: float = clampf(_elapsed / _duration, 0.0, 1.0)
	if _inner_disc != null:
		var s: float = maxf(0.05, progress)
		_inner_disc.scale = Vector3(s, 1.0, s)
	if _elapsed >= _duration:
		queue_free()
