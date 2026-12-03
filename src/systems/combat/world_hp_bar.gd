class_name WorldHPBar
extends Node3D
## Barra de vida 3D compacta e limpa para inimigos e estruturas defensivas.

var _bg_mesh: MeshInstance3D = null
var _fill_mesh: MeshInstance3D = null
var _fill_mat: StandardMaterial3D = null
var _width: float = 1.4
var _fill_color: Color = Color(0.25, 0.90, 0.45)


func setup(width: float = 1.4, fill_color: Color = Color(0.25, 0.90, 0.45)) -> void:
	_width = width
	_fill_color = fill_color

	_bg_mesh = MeshInstance3D.new()
	var bg_box := BoxMesh.new()
	bg_box.size = Vector3(_width + 0.08, 0.14, 0.06)
	_bg_mesh.mesh = bg_box
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.05, 0.07, 0.10, 0.88)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bg_mesh.material_override = bg_mat
	add_child(_bg_mesh)

	_fill_mesh = MeshInstance3D.new()
	var fill_box := BoxMesh.new()
	fill_box.size = Vector3(_width, 0.09, 0.08)
	_fill_mesh.mesh = fill_box
	_fill_mat = StandardMaterial3D.new()
	_fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fill_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_fill_mat.albedo_color = _fill_color
	_fill_mesh.material_override = _fill_mat
	_fill_mesh.position = Vector3(0.0, 0.0, 0.02)
	add_child(_fill_mesh)


func update_ratio(ratio: float, force_show: bool = false, custom_color: Color = Color(-1, -1, -1)) -> void:
	var r: float = clampf(ratio, 0.0, 1.0)
	visible = force_show or r < 0.99
	if not visible or _fill_mesh == null:
		return
	_fill_mesh.scale.x = maxf(0.02, r)
	_fill_mesh.position.x = -(_width * (1.0 - r)) * 0.5
	if _fill_mat != null:
		if custom_color.r >= 0.0:
			_fill_mat.albedo_color = custom_color
		else:
			_fill_mat.albedo_color = _fill_color
