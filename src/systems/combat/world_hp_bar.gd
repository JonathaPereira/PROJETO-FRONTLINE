class_name WorldHPBar
extends Node3D
## Barra de vida 3D compacta e limpa para inimigos e estruturas defensivas.

var _fill_mesh: MeshInstance3D = null
var _fill_mat: StandardMaterial3D = null
var _width: float = 1.4
var _fill_color: Color = Color(0.25, 0.90, 0.45)
var _readout: Label3D
var _readout_text: String = ""


func setup(width: float = 1.4, fill_color: Color = Color(0.25, 0.90, 0.45), show_value: bool = false) -> void:
	_width = width
	_fill_color = fill_color
	_add_layer(Vector2(_width + 0.12, 0.18), Color(0.015, 0.024, 0.034), 0.0)
	_add_layer(Vector2(_width, 0.115), Color(0.19, 0.23, 0.28), 0.004)
	_fill_mesh = _add_layer(Vector2(_width, 0.115), _fill_color, 0.008)
	_fill_mat = _fill_mesh.material_override as StandardMaterial3D
	if show_value:
		_readout = Label3D.new()
		_readout.position = Vector3(0, -0.22, 0.012)
		_readout.font_size = 32
		_readout.pixel_size = 0.0075
		_readout.outline_size = 8
		add_child(_readout)


func _add_layer(size: Vector2, tint: Color, depth: float) -> MeshInstance3D:
	var plane := QuadMesh.new()
	plane.size = size
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	var layer := MeshInstance3D.new()
	layer.mesh = plane
	layer.material_override = material
	layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	layer.position.z = depth
	add_child(layer)
	return layer


func update_ratio(ratio: float, force_show: bool = false, custom_color: Color = Color(-1, -1, -1), current_hp: int = -1, maximum_hp: int = -1) -> void:
	var r: float = clampf(ratio, 0.0, 1.0)
	var camera: Camera3D = get_viewport().get_camera_3d()
	visible = camera != null and r > 0.0 and (force_show or r < 0.999) \
		and camera.global_position.distance_squared_to(global_position) <= 48.0 * 48.0 \
		and not camera.is_position_behind(global_position)
	if not visible or _fill_mesh == null:
		return
	global_basis = camera.global_basis.orthonormalized()
	_fill_mesh.scale.x = r
	_fill_mesh.position.x = -(_width * (1.0 - r)) * 0.5
	_fill_mat.albedo_color = custom_color if custom_color.r >= 0.0 else _fill_color
	if _readout != null:
		_readout.visible = maximum_hp > 0 and camera.global_position.distance_squared_to(global_position) <= 19.0 * 19.0
		if _readout.visible:
			var value: String = "%d / %d" % [current_hp, maximum_hp]
			if value != _readout_text:
				_readout_text = value
				_readout.text = value
