class_name FieldObjectiveNode
extends Node3D
## Apresentação local dos objetivos. Nenhum componente participa da colisão.

const TERMINAL: String = "res://assets/models/environment/utility_box_02/utility_box_02_1k.gltf"
const GENERATOR: String = "res://assets/models/environment/portable_generator/portable_generator_1k.gltf"

var _ring: MeshInstance3D
var _progress_mesh: ImmediateMesh
var _progress_visual: float = -1.0


func setup(kind: StringName, radius: float) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var tint: Color = tint_for(kind)
	_ring = MeshInstance3D.new()
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.075
	ring.outer_radius = radius
	ring.rings = 56
	ring.ring_segments = 6
	_ring.mesh = ring
	_ring.position.y = 0.072
	_ring.material_override = _emissive(tint, 0.82)
	add_child(_ring)

	var progress := MeshInstance3D.new()
	progress.position.y = 0.105
	progress.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	progress.material_override = _emissive(tint.lerp(Color.WHITE, 0.36), 1.6)
	_progress_mesh = ImmediateMesh.new()
	progress.mesh = _progress_mesh
	add_child(progress)

	if kind != &"elite_bounty":
		var is_relay: bool = kind == &"core_overcharge"
		var fitted: Vector3 = Vector3(1.68, 1.58, 0.92) if is_relay else Vector3(1.96, 1.39, 1.32)
		var model := AssetSwapHelper.attach_fitted_model(self, TERMINAL if is_relay else GENERATOR, fitted, true, -0.32, 0.0, false, true)
		if model != null:
			model.name = "IndustrialHousing"
	var beacon := Label3D.new()
	beacon.text = "◆"
	beacon.font_size = 72
	beacon.outline_size = 9
	beacon.pixel_size = 0.008
	beacon.modulate = tint
	beacon.outline_modulate = Color(0.035, 0.07, 0.10, 0.92)
	beacon.position.y = 2.8 if kind == &"elite_bounty" else 2.13
	beacon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	beacon.shaded = false
	add_child(beacon)


func show_progress(fraction: float, radius: float) -> void:
	if _progress_mesh == null or absf(fraction - _progress_visual) < 0.006:
		return
	_progress_visual = fraction
	_progress_mesh.clear_surfaces()
	if fraction <= 0.0:
		return
	var segments: int = maxi(1, ceili(fraction * 56.0))
	_progress_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i: int in range(segments + 1):
		var angle: float = TAU * fraction * float(i) / segments
		var point := Vector3(sin(angle), 0.0, -cos(angle))
		_progress_mesh.surface_add_vertex(point * (radius - 0.24))
		_progress_mesh.surface_add_vertex(point * (radius - 0.12))
	_progress_mesh.surface_end()


static func tint_for(kind: StringName) -> Color:
	return Color(0.26, 0.90, 0.98) if kind == &"core_overcharge" else Color(1.0, 0.75, 0.26)


func _emissive(tint: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
