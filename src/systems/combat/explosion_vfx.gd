class_name ExplosionVFX
extends Node3D
## Explosão estilizada com núcleo incandescente HDR (bloom via Glow) e onda de choque no solo.
## Etapa 16.1: sem OmniLight3D — luzes dinâmicas por explosão causavam estrobo claro/escuro na arena.

var _elapsed: float = 0.0
var _duration: float = 0.40
var _target_radius: float = 4.0
var _core_mesh: MeshInstance3D = null
var _ring_mesh: MeshInstance3D = null
var _core_mat: StandardMaterial3D = null
var _ring_mat: StandardMaterial3D = null
var _base_color: Color = Color(1.0, 0.55, 0.15, 0.72)


func setup(world_pos: Vector3, radius: float, color: Color = Color(1.0, 0.55, 0.15, 0.72), duration: float = 0.40) -> void:
	global_position = world_pos + Vector3(0.0, 0.2, 0.0)
	_target_radius = maxf(0.6, radius)
	_duration = maxf(0.12, duration)
	_base_color = color

	# Esfera de chama HDR (gera bloom pelo Glow sem piscar iluminação da cena)
	_core_mesh = MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	_core_mesh.mesh = sphere
	_core_mat = StandardMaterial3D.new()
	_core_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core_mat.albedo_color = Color(color.r * 1.6, color.g * 1.6, color.b * 1.6, color.a)
	_core_mesh.material_override = _core_mat
	_core_mesh.scale = Vector3.ONE * 0.3
	add_child(_core_mesh)

	# Anel de onda de choque horizontal
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.84
	torus.outer_radius = 1.0
	_ring_mesh.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.albedo_color = Color(1.0, 0.85, 0.55, 0.8)
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.scale = Vector3(0.25, 0.15, 0.25)
	add_child(_ring_mesh)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / _duration, 0.0, 1.0)
	var ease_out: float = 1.0 - pow(1.0 - t, 2.0)

	if _core_mesh != null:
		var s: float = lerpf(0.25, _target_radius * 0.82, ease_out)
		_core_mesh.scale = Vector3(s, s * 0.65, s)
	if _core_mat != null:
		var hdr: float = lerpf(1.6, 1.0, t)
		_core_mat.albedo_color = Color(_base_color.r * hdr, _base_color.g * hdr, _base_color.b * hdr, (1.0 - t) * 0.72)

	if _ring_mesh != null:
		var rs: float = lerpf(0.3, _target_radius * 1.15, ease_out)
		_ring_mesh.scale = Vector3(rs, 0.18, rs)
	if _ring_mat != null:
		_ring_mat.albedo_color.a = (1.0 - t) * 0.82

	if _elapsed >= _duration:
		queue_free()
