class_name CardElementEmblem
extends Control

var element: StringName = &""
var tint := Color.WHITE


func _draw() -> void:
	var center: Vector2 = size * 0.5
	draw_circle(center, 29.0, Color(tint, 0.08))
	draw_arc(center, 25.5, 0.0, TAU, 48, Color(tint, 0.30), 1.0, true)
	draw_arc(center, 30.0, -2.76, -0.38, 25, Color(tint, 0.44), 1.0, true)
	draw_arc(center, 30.0, 0.38, 2.76, 25, Color(tint, 0.44), 1.0, true)
	match element:
		&"fire":
			_draw_flame(center)
		&"shock":
			draw_colored_polygon(_offset(center, [Vector2(4,-23), Vector2(-15,4), Vector2(-2,4),
				Vector2(-7,23), Vector2(16,-5), Vector2(3,-5)]), tint)
		&"ice":
			for i: int in 6:
				var axis := Vector2.UP.rotated(TAU * i / 6.0)
				var side := axis.orthogonal()
				var branch: Vector2 = center + axis * 12.0
				draw_line(center, center + axis * 20.0, tint, 2.6, true)
				draw_line(branch, branch + axis * 4.0 + side * 5.0, tint, 2.3, true)
				draw_line(branch, branch + axis * 4.0 - side * 5.0, tint, 2.3, true)


func _draw_flame(center: Vector2) -> void:
	var flame := _offset(center, [Vector2(-11,16), Vector2(-16,8), Vector2(-15,0), Vector2(-8,-11),
		Vector2(-7,-3), Vector2(1,-11), Vector2(3,-24), Vector2(11,-12), Vector2(12,-3),
		Vector2(16,-7), Vector2(18,6), Vector2(15,15), Vector2(8,20), Vector2(-4,20)])
	draw_colored_polygon(flame, tint)
	draw_colored_polygon(_offset(center, [Vector2(-6,14), Vector2(-4,7), Vector2(4,-3),
		Vector2(4,6), Vector2(9,9), Vector2(7,16), Vector2(1,18)]), Color(1.0, 0.88, 0.55))


func _offset(center: Vector2, points: Array[Vector2]) -> PackedVector2Array:
	var result := PackedVector2Array()
	for point: Vector2 in points:
		result.append(center + point)
	return result
