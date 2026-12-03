class_name HUDTacticalIcon
extends Control
## Ícones vetoriais táticos AAA estilo mockup para armas, torretas e equipamentos do HUD (Etapa 21 — Fase M5).

const SUPPORTED_ICONS: Array[StringName] = [
	&"assault",
	&"plasma",
	&"grenade_launcher",
	&"sniper",
	&"auto_turret",
	&"cannon_turret",
	&"freeze_turret",
	&"defense_barrier",
	&"frag_grenade",
	&"portable_mine",
]

@export var icon_id: StringName = &"assault"
@export var tint_color: Color = Color(0.92, 0.96, 1.0, 0.95)
@export var accent_color: Color = Color(0.24, 0.90, 1.0, 0.95)


func set_icon(p_id: StringName, p_tint: Color = Color(0.92, 0.96, 1.0, 0.95), p_accent: Color = Color(0.24, 0.90, 1.0, 0.95)) -> void:
	if icon_id != p_id or tint_color != p_tint or accent_color != p_accent:
		icon_id = p_id
		tint_color = p_tint
		accent_color = p_accent
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 4.0 or h <= 4.0:
		return

	var col: Color = tint_color
	var dim: Color = Color(col.r, col.g, col.b, col.a * 0.48)
	var acc: Color = accent_color
	var cx: float = w * 0.5
	var cy: float = h * 0.5
	var u: float = minf(w / 44.0, h / 32.0)

	match icon_id:
		&"assault":
			# Coronha + corpo + carregador curvo + cano M41
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - 18.0 * u, cy + 4.0 * u),
				Vector2(cx - 18.0 * u, cy - 3.0 * u),
				Vector2(cx - 10.0 * u, cy - 2.0 * u),
				Vector2(cx - 10.0 * u, cy + 3.0 * u),
			]), dim)
			draw_rect(Rect2(cx - 10.0 * u, cy - 3.5 * u, 19.0 * u, 6.0 * u), col, true)
			draw_rect(Rect2(cx - 4.0 * u, cy - 6.0 * u, 6.5 * u, 2.5 * u), acc, true) # Alça de mira
			draw_rect(Rect2(cx + 9.0 * u, cy - 2.0 * u, 10.5 * u, 2.2 * u), col, true) # Cano
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - 1.5 * u, cy + 2.5 * u),
				Vector2(cx + 2.5 * u, cy + 2.5 * u),
				Vector2(cx + 4.5 * u, cy + 10.0 * u),
				Vector2(cx + 0.5 * u, cy + 10.0 * u),
			]), col)
			draw_line(Vector2(cx - 6.0 * u, cy + 2.5 * u), Vector2(cx - 8.5 * u, cy + 8.5 * u), col, maxf(1.5, 2.2 * u))

		&"plasma":
			draw_rect(Rect2(cx - 15.0 * u, cy - 3.0 * u, 22.0 * u, 7.0 * u), col, true)
			draw_rect(Rect2(cx - 2.0 * u, cy - 4.5 * u, 9.0 * u, 4.0 * u), acc, true)
			draw_rect(Rect2(cx + 7.0 * u, cy - 2.2 * u, 10.0 * u, 4.5 * u), dim, true)
			draw_line(Vector2(cx + 7.0 * u, cy), Vector2(cx + 18.0 * u, cy), acc, maxf(1.5, 2.2 * u))
			draw_line(Vector2(cx - 8.0 * u, cy + 4.0 * u), Vector2(cx - 10.0 * u, cy + 9.5 * u), col, maxf(1.5, 2.2 * u))

		&"grenade_launcher":
			draw_rect(Rect2(cx - 16.0 * u, cy - 2.5 * u, 9.0 * u, 5.5 * u), dim, true)
			draw_circle(Vector2(cx - 1.5 * u, cy + 0.5 * u), 6.2 * u, col)
			draw_circle(Vector2(cx - 1.5 * u, cy + 0.5 * u), 2.5 * u, acc)
			draw_rect(Rect2(cx + 4.5 * u, cy - 3.0 * u, 12.0 * u, 5.5 * u), col, true)
			draw_line(Vector2(cx - 9.0 * u, cy + 3.0 * u), Vector2(cx - 11.0 * u, cy + 9.0 * u), col, maxf(1.5, 2.2 * u))

		&"sniper":
			draw_rect(Rect2(cx - 19.0 * u, cy - 1.5 * u, 18.0 * u, 4.2 * u), col, true)
			draw_rect(Rect2(cx - 6.0 * u, cy - 5.5 * u, 11.0 * u, 2.5 * u), acc, true) # Luneta
			draw_rect(Rect2(cx - 1.0 * u, cy - 1.5 * u, 20.5 * u, 2.0 * u), col, true) # Cano longo
			draw_line(Vector2(cx + 8.0 * u, cy + 1.0 * u), Vector2(cx + 12.0 * u, cy + 7.5 * u), dim, maxf(1.2, 1.5 * u))

		&"auto_turret":
			# Tripé/pedestal + cúpula + lente ciano + canos rotativos (mockup)
			draw_line(Vector2(cx - 8.5 * u, cy + 11.5 * u), Vector2(cx - 2.5 * u, cy + 1.5 * u), dim, maxf(1.5, 2.2 * u))
			draw_line(Vector2(cx + 8.5 * u, cy + 11.5 * u), Vector2(cx + 2.5 * u, cy + 1.5 * u), dim, maxf(1.5, 2.2 * u))
			draw_rect(Rect2(cx - 10.0 * u, cy + 10.5 * u, 20.0 * u, 2.5 * u), col, true)
			draw_rect(Rect2(cx - 7.5 * u, cy - 6.5 * u, 12.5 * u, 8.5 * u), col, true)
			draw_circle(Vector2(cx + 0.5 * u, cy - 5.0 * u), 2.6 * u, acc)
			draw_rect(Rect2(cx + 5.0 * u, cy - 5.0 * u, 11.5 * u, 2.2 * u), col, true)
			draw_rect(Rect2(cx + 5.0 * u, cy - 1.8 * u, 11.5 * u, 2.2 * u), col, true)

		&"cannon_turret":
			draw_rect(Rect2(cx - 11.0 * u, cy + 8.5 * u, 22.0 * u, 4.0 * u), dim, true)
			draw_rect(Rect2(cx - 9.0 * u, cy - 5.5 * u, 15.0 * u, 11.0 * u), col, true)
			draw_rect(Rect2(cx - 3.5 * u, cy - 9.0 * u, 7.0 * u, 3.5 * u), acc, true) # Torre ótica
			draw_rect(Rect2(cx + 5.5 * u, cy - 4.0 * u, 12.5 * u, 3.4 * u), col, true)
			draw_rect(Rect2(cx + 5.5 * u, cy + 0.5 * u, 12.5 * u, 3.4 * u), col, true)

		&"freeze_turret":
			draw_rect(Rect2(cx - 9.0 * u, cy + 9.0 * u, 18.0 * u, 3.5 * u), dim, true)
			draw_rect(Rect2(cx - 5.5 * u, cy - 3.5 * u, 11.0 * u, 12.5 * u), col, true)
			# Cristal losango criogênico no topo
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, cy - 13.0 * u),
				Vector2(cx + 5.5 * u, cy - 6.0 * u),
				Vector2(cx, cy + 1.0 * u),
				Vector2(cx - 5.5 * u, cy - 6.0 * u),
			]), acc)
			draw_line(Vector2(cx - 10.5 * u, cy - 4.0 * u), Vector2(cx - 6.0 * u, cy - 8.5 * u), acc, maxf(1.4, 1.8 * u))
			draw_line(Vector2(cx + 10.5 * u, cy - 4.0 * u), Vector2(cx + 6.0 * u, cy - 8.5 * u), acc, maxf(1.4, 1.8 * u))

		&"defense_barrier":
			# Escudo tático hexagonal com reforço interno
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx, cy - 11.5 * u),
				Vector2(cx + 10.5 * u, cy - 6.5 * u),
				Vector2(cx + 9.0 * u, cy + 5.0 * u),
				Vector2(cx, cy + 12.0 * u),
				Vector2(cx - 9.0 * u, cy + 5.0 * u),
				Vector2(cx - 10.5 * u, cy - 6.5 * u),
			]), dim)
			draw_polyline(PackedVector2Array([
				Vector2(cx, cy - 11.5 * u),
				Vector2(cx + 10.5 * u, cy - 6.5 * u),
				Vector2(cx + 9.0 * u, cy + 5.0 * u),
				Vector2(cx, cy + 12.0 * u),
				Vector2(cx - 9.0 * u, cy + 5.0 * u),
				Vector2(cx - 10.5 * u, cy - 6.5 * u),
				Vector2(cx, cy - 11.5 * u),
			]), col, maxf(1.6, 2.0 * u))
			draw_line(Vector2(cx, cy - 6.0 * u), Vector2(cx, cy + 6.0 * u), acc, maxf(1.5, 2.0 * u))
			draw_line(Vector2(cx - 5.0 * u, cy - 1.5 * u), Vector2(cx + 5.0 * u, cy - 1.5 * u), acc, maxf(1.5, 2.0 * u))

		&"frag_grenade":
			draw_rect(Rect2(cx - 3.5 * u, cy - 10.5 * u, 7.0 * u, 4.0 * u), dim, true)
			draw_arc(Vector2(cx + 4.5 * u, cy - 9.5 * u), 2.5 * u, 0.0, TAU, 12, acc, maxf(1.2, 1.5 * u))
			draw_circle(Vector2(cx, cy + 2.0 * u), 8.2 * u, col)
			draw_line(Vector2(cx - 6.0 * u, cy + 2.0 * u), Vector2(cx + 6.0 * u, cy + 2.0 * u), dim, maxf(1.2, 1.5 * u))

		&"portable_mine":
			draw_circle(Vector2(cx, cy + 1.5 * u), 9.5 * u, dim)
			draw_arc(Vector2(cx, cy + 1.5 * u), 9.5 * u, 0.0, TAU, 20, col, maxf(1.4, 1.8 * u))
			draw_circle(Vector2(cx, cy + 1.5 * u), 3.4 * u, acc)
			for i: int in range(4):
				var a: float = PI * 0.25 + TAU * float(i) / 4.0
				draw_circle(Vector2(cx + cos(a) * 6.5 * u, cy + 1.5 * u + sin(a) * 6.5 * u), 1.4 * u, col)
