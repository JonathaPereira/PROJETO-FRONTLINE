class_name FloatingText3D
extends Label3D
## Texto flutuante 3D para feedback imediato de sucatas, reparo e eventos em campo.

var _lifetime: float = 1.15
var _elapsed: float = 0.0
var _rise_speed: float = 2.2


func setup(world_pos: Vector3, text_value: String, text_color: Color = Color(1.0, 0.88, 0.3)) -> void:
	global_position = world_pos + Vector3(0.0, 1.8, 0.0)
	text = text_value
	modulate = text_color
	outline_modulate = Color(0.05, 0.05, 0.08, 0.95)
	outline_size = 10
	font_size = 38
	pixel_size = 0.015
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true


func _process(delta: float) -> void:
	_elapsed += delta
	global_position.y += _rise_speed * delta
	var alpha: float = clampf(1.0 - (_elapsed / _lifetime), 0.0, 1.0)
	modulate.a = alpha
	outline_modulate.a = alpha
	if _elapsed >= _lifetime:
		queue_free()
