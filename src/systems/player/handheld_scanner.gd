class_name HandheldScanner
extends Node3D

const CASING := "res://assets/models/environment/power_box_01/power_box_01_1k.gltf"

var _readout: Label3D


func _ready() -> void:
	AssetSwapHelper.attach_fitted_model(self, CASING, Vector3(0.176, 0.233, 0.073), false, 0.0, -0.112)
	var display_panel := MeshInstance3D.new()
	var display_mesh := QuadMesh.new()
	display_mesh.size = Vector2(0.139, 0.153)
	display_panel.mesh = display_mesh
	display_panel.position = Vector3(0, 0.017, 0.040)
	var screen_material := StandardMaterial3D.new()
	screen_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen_material.albedo_color = Color(0.014, 0.072, 0.060)
	display_panel.material_override = screen_material
	add_child(display_panel)
	_readout = Label3D.new()
	_readout.font_size = 32
	_readout.pixel_size = 0.00046
	_readout.outline_size = 0
	_readout.modulate = Color(0.48, 1.0, 0.76)
	_readout.position = Vector3(0, 0.022, 0.041)
	add_child(_readout)


func set_contacts(count: int, elite: int, bearing: String, distance: int) -> void:
	if count == 0:
		_readout.text = "BIO SCAN\nSEM CONTATOS\nRAIO 35 m"
	else:
		_readout.text = "BIO SCAN\n%02d CONTATOS\n%02d ELITE\n%s · %d m" % [count, elite, bearing, distance]
