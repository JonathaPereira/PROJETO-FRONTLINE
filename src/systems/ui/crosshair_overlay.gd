class_name CrosshairOverlay
extends Control
## Retícula tática responsiva com expansão ao disparar, hit marker (Etapa 6) e anel de progresso.

var _local_player: PlayerSoldier = null
var _spread_anim: float = 0.0
var _hit_marker_timer: float = 0.0
var _hit_marker_is_kill: bool = false


func _ready() -> void:
	EventBus.local_hit_confirmed.connect(_on_local_hit_confirmed)


func set_local_player(player: PlayerSoldier) -> void:
	_local_player = player


func _on_local_hit_confirmed(is_kill: bool) -> void:
	_hit_marker_timer = 0.16 if is_kill else 0.12
	_hit_marker_is_kill = is_kill


func _process(delta: float) -> void:
	if not visible:
		return
	var target_spread: float = 0.0
	if _local_player != null and is_instance_valid(_local_player):
		if _local_player.input_state != null and _local_player.input_state.is_firing:
			target_spread = 7.0
	_spread_anim = lerpf(_spread_anim, target_spread, minf(1.0, delta * 18.0))
	if _hit_marker_timer > 0.0:
		_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)
	queue_redraw()


func _draw() -> void:
	if _local_player == null or not is_instance_valid(_local_player):
		return
	if _local_player.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
		return

	var center: Vector2
	var assist_on: bool = false
	if InputDeviceManager.is_using_gamepad():
		var cam: Camera3D = _local_player.camera_3d
		if cam != null and cam.is_inside_tree():
			var aim_pt: Vector3 = _local_player.get_aim_world_position() + Vector3(0.0, 0.9, 0.0)
			center = cam.unproject_position(aim_pt)
			assist_on = _local_player.is_aim_assist_active
		else:
			center = size * 0.5
	else:
		center = get_local_mouse_position()

	var color: Color = FrontlineTheme.ACCENT_AMBER if _local_player.is_build_mode_active else (Color(0.35, 1.0, 0.65) if assist_on else FrontlineTheme.ACCENT_CYAN)
	var gap: float = 6.0 + _spread_anim
	var len_tick: float = 7.0

	draw_circle(center, 2.0, color)
	draw_line(center + Vector2(-gap - len_tick, 0.0), center + Vector2(-gap, 0.0), color, 1.8)
	draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + len_tick, 0.0), color, 1.8)
	draw_line(center + Vector2(0.0, -gap - len_tick), center + Vector2(0.0, -gap), color, 1.8)
	draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + len_tick), color, 1.8)

	# Hit Marker diagonal (X)
	if _hit_marker_timer > 0.0:
		var alpha: float = clampf(_hit_marker_timer / 0.14, 0.0, 1.0)
		var hm_col := Color(1.0, 0.28, 0.22, alpha) if _hit_marker_is_kill else Color(1.0, 0.96, 0.88, alpha)
		var inner: float = 5.0
		var outer: float = 12.0 if _hit_marker_is_kill else 10.0
		var w: float = 2.6 if _hit_marker_is_kill else 2.0
		draw_line(center + Vector2(-outer, -outer), center + Vector2(-inner, -inner), hm_col, w)
		draw_line(center + Vector2(inner, inner), center + Vector2(outer, outer), hm_col, w)
		draw_line(center + Vector2(outer, -outer), center + Vector2(inner, -inner), hm_col, w)
		draw_line(center + Vector2(-inner, inner), center + Vector2(-outer, outer), hm_col, w)

	# Anel de interação (reparo/revive) ou recarga
	if _local_player.interaction_progress > 0.01:
		draw_arc(center, 18.0, -PI * 0.5, -PI * 0.5 + TAU * _local_player.interaction_progress, 28, FrontlineTheme.ACCENT_GREEN, 2.6)
	elif _local_player.is_reloading:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
		draw_arc(center, 16.0, 0.0, TAU, 24, Color(FrontlineTheme.ACCENT_AMBER.r, FrontlineTheme.ACCENT_AMBER.g, FrontlineTheme.ACCENT_AMBER.b, 0.4 + pulse * 0.5), 2.0)
