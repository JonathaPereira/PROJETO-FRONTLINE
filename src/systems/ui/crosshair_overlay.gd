class_name CrosshairOverlay
extends Control
## Retícula tática responsiva com expansão ao disparar, hit marker (Etapa 6) e anel de progresso.

const DAMAGE_ARC_DURATION: float = 1.15
const DAMAGE_ARC_RADIUS: float = 82.0
const DAMAGE_ARC_HALF_SPAN: float = 0.34
const MAX_DAMAGE_ARCS: int = 6

var _local_player: PlayerSoldier = null
var _spread_anim: float = 0.0
var _hit_marker_timer: float = 0.0
var _hit_marker_is_kill: bool = false
var _hit_marker_is_critical: bool = false
var _damage_arcs: Array[Dictionary] = []


func _ready() -> void:
	EventBus.local_hit_confirmed.connect(_on_local_hit_confirmed)
	EventBus.local_player_damaged_from.connect(_on_local_player_damaged_from)


func set_local_player(player: PlayerSoldier) -> void:
	_local_player = player


func _on_local_hit_confirmed(is_kill: bool, is_critical: bool = false) -> void:
	_hit_marker_timer = 0.23 if is_critical else (0.16 if is_kill else 0.12)
	_hit_marker_is_critical = is_critical
	_hit_marker_is_kill = is_kill


func _on_local_player_damaged_from(world_source_pos: Vector3, trauma: float) -> void:
	register_directional_damage(world_source_pos, clampf(trauma * 2.6, 0.55, 1.35))


func register_directional_damage(source_world_pos: Vector3, intensity: float = 1.0) -> void:
	if _damage_arcs.size() >= MAX_DAMAGE_ARCS:
		_damage_arcs.pop_front()
	_damage_arcs.append({
		"source": source_world_pos,
		"timer": DAMAGE_ARC_DURATION,
		"max_t": DAMAGE_ARC_DURATION,
		"intensity": clampf(intensity, 0.4, 1.5),
	})


static func compute_damage_arc_angle(player_pos: Vector3, source_pos: Vector3, cam_yaw: float) -> float:
	var delta_xz := Vector2(source_pos.x - player_pos.x, source_pos.z - player_pos.z)
	if delta_xz.length_squared() < 0.0001:
		return PI * 0.5
	var rel: Vector2 = TacticalMinimap.project_world_xz_to_radar(delta_xz, cam_yaw)
	return atan2(rel.y, rel.x)


func _process(delta: float) -> void:
	if not visible:
		return
	var target_spread: float = 0.0
	if _local_player != null and is_instance_valid(_local_player):
		if _local_player.input_state != null and _local_player.input_state.is_firing:
			target_spread += 7.0
		if _local_player.is_fps_mode():
			var move_ratio: float = clampf(_local_player._smoothed_move_vel.length() / PlayerSoldier.MOVE_SPEED, 0.0, 1.0)
			target_spread += move_ratio * 6.0
	_spread_anim = lerpf(_spread_anim, target_spread, minf(1.0, delta * 18.0))
	if _hit_marker_timer > 0.0:
		_hit_marker_timer = maxf(0.0, _hit_marker_timer - delta)
	for i: int in range(_damage_arcs.size() - 1, -1, -1):
		var t_rem: float = float(_damage_arcs[i].get("timer", 0.0)) - delta
		if t_rem <= 0.0:
			_damage_arcs.remove_at(i)
		else:
			_damage_arcs[i]["timer"] = t_rem
	queue_redraw()


func _draw() -> void:
	if _local_player == null or not is_instance_valid(_local_player):
		return
	if _local_player.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
		return

	var center: Vector2
	var assist_on: bool = false
	var is_fps: bool = _local_player.is_fps_mode()
	var ads_b: float = _local_player.get_ads_blend() if is_fps else 0.0
	if is_fps:
		center = size * 0.5
		assist_on = _local_player.is_aim_assist_active
	elif InputDeviceManager.is_using_gamepad():
		var cam: Camera3D = _local_player.camera_3d
		if cam != null and cam.is_inside_tree():
			var aim_pt: Vector3 = _local_player.get_aim_world_position() + Vector3(0.0, 0.9, 0.0)
			center = cam.unproject_position(_local_player.get_aim_world_position() if _local_player.input_state.aim_at_enemy else aim_pt)
			assist_on = _local_player.is_aim_assist_active
		else:
			center = size * 0.5
	else:
		center = get_local_mouse_position()

	var color: Color = FrontlineTheme.ACCENT_AMBER if _local_player.is_build_mode_active else (Color(0.35, 1.0, 0.65) if assist_on else FrontlineTheme.ACCENT_CYAN)
	var gap: float = (6.0 + _spread_anim) * lerpf(1.0, 0.45, ads_b)
	var len_tick: float = 7.0

	var sniper_alpha: float = _local_player.fps_viewmodel_rig.sniper_scope_alpha if (is_fps and _local_player.fps_viewmodel_rig != null) else 0.0
	if is_fps and _local_player.mounted_turret_uid > 0:
		var gun_col: Color = Color(0.35, 1.0, 0.65) if assist_on else FrontlineTheme.ACCENT_AMBER
		draw_circle(center, 2.2, gun_col)
		draw_arc(center, 18.0, 0.0, TAU, 32, Color(gun_col.r, gun_col.g, gun_col.b, 0.45), 1.4)
		for side: float in [-1.0, 1.0]:
			var bx: float = center.x + side * 24.0
			draw_line(Vector2(bx, center.y - 10.0), Vector2(bx, center.y + 10.0), gun_col, 2.0)
			draw_line(Vector2(bx, center.y - 10.0), Vector2(bx - side * 6.0, center.y - 10.0), gun_col, 2.0)
			draw_line(Vector2(bx, center.y + 10.0), Vector2(bx - side * 6.0, center.y + 10.0), gun_col, 2.0)
		draw_line(center - Vector2(gap + len_tick, 0.0), center - Vector2(gap, 0.0), gun_col, 1.8)
		draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + len_tick, 0.0), gun_col, 1.8)
	elif is_fps and _local_player.active_weapon_index == 3 and sniper_alpha > 0.04:
		_draw_sniper_scope_overlay(center, sniper_alpha, assist_on)
	else:
		var ch_col: Color = color
		if is_fps and _local_player.fps_viewmodel_rig != null:
			ch_col.a *= 1.0 - _local_player.fps_viewmodel_rig.get_optic_alignment_weight()
		if ch_col.a > 0.02:
			var w_idx: int = _local_player.active_weapon_index if is_fps else 0
			if w_idx == 1:
				draw_arc(center, gap + 2.0, 0.0, TAU, 28, Color(ch_col.r, ch_col.g, ch_col.b, ch_col.a * 0.55), 1.3)
				draw_circle(center, 1.8, ch_col)
				for diag: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
					var dn: Vector2 = diag.normalized()
					draw_line(center + dn * (gap + 1.0), center + dn * (gap + len_tick), ch_col, 1.7)
			elif w_idx == 2:
				var gl_col := Color(1.0, 0.64, 0.18, ch_col.a) if not assist_on else ch_col
				draw_circle(center, 2.1, gl_col)
				draw_arc(center, gap + 6.0, -0.55, 0.55, 16, gl_col, 1.9)
				draw_arc(center, gap + 6.0, PI - 0.55, PI + 0.55, 16, gl_col, 1.9)
			elif w_idx == 3:
				var sn_gap: float = gap + 4.0
				draw_line(center + Vector2(-sn_gap - 12.0, 0.0), center + Vector2(-sn_gap, 0.0), ch_col, 1.4)
				draw_line(center + Vector2(sn_gap, 0.0), center + Vector2(sn_gap + 12.0, 0.0), ch_col, 1.4)
				draw_line(center + Vector2(0.0, -sn_gap - 12.0), center + Vector2(0.0, -sn_gap), ch_col, 1.4)
				draw_line(center + Vector2(0.0, sn_gap), center + Vector2(0.0, sn_gap + 12.0), ch_col, 1.4)
			else:
				draw_circle(center, 2.0, ch_col)
				draw_line(center + Vector2(-gap - len_tick, 0.0), center + Vector2(-gap, 0.0), ch_col, 1.8)
				draw_line(center + Vector2(gap, 0.0), center + Vector2(gap + len_tick, 0.0), ch_col, 1.8)
				draw_line(center + Vector2(0.0, -gap - len_tick), center + Vector2(0.0, -gap), ch_col, 1.8)
				draw_line(center + Vector2(0.0, gap), center + Vector2(0.0, gap + len_tick), ch_col, 1.8)

	# Arcos direcionais de dano (consciência situacional 360° em FPS e Iso)
	if not _damage_arcs.is_empty():
		var arc_center: Vector2 = size * 0.5
		var cam_yaw: float = _local_player.get_camera_yaw()
		for arc_d: Dictionary in _damage_arcs:
			var t_rem: float = float(arc_d.get("timer", 0.0))
			var t_max: float = maxf(0.1, float(arc_d.get("max_t", DAMAGE_ARC_DURATION)))
			var inten: float = float(arc_d.get("intensity", 1.0))
			var arc_alpha: float = clampf(t_rem / t_max, 0.0, 1.0)
			var src_pos: Vector3 = arc_d.get("source", Vector3.ZERO) as Vector3
			var ang: float = compute_damage_arc_angle(_local_player.global_position, src_pos, cam_yaw)
			var r_glow: float = DAMAGE_ARC_RADIUS + 2.0
			var r_core: float = DAMAGE_ARC_RADIUS
			var glow_col := Color(1.0, 0.24, 0.14, arc_alpha * 0.45 * minf(1.2, inten))
			var core_col := Color(1.0, 0.34, 0.22, arc_alpha * 0.94 * minf(1.2, inten))
			draw_arc(arc_center, r_glow, ang - DAMAGE_ARC_HALF_SPAN, ang + DAMAGE_ARC_HALF_SPAN, 20, glow_col, 9.0)
			draw_arc(arc_center, r_core, ang - DAMAGE_ARC_HALF_SPAN, ang + DAMAGE_ARC_HALF_SPAN, 20, core_col, 4.2)
			var dir_v := Vector2(cos(ang), sin(ang))
			var perp_v := Vector2(-dir_v.y, dir_v.x)
			var tip_p: Vector2 = arc_center + dir_v * (r_core + 11.0)
			var b1_p: Vector2 = arc_center + dir_v * (r_core + 2.0) + perp_v * 5.5
			var b2_p: Vector2 = arc_center + dir_v * (r_core + 2.0) - perp_v * 5.5
			draw_colored_polygon(PackedVector2Array([tip_p, b1_p, b2_p]), core_col)

	# Hit Marker diagonal (X)
	if _hit_marker_timer > 0.0:
		var alpha: float = clampf(_hit_marker_timer / 0.14, 0.0, 1.0)
		var hm_col := Color(1.0, 0.28, 0.22, alpha) if _hit_marker_is_kill else Color(1.0, 0.96, 0.88, alpha)
		var inner: float = 5.0
		var outer: float = 15.5 if _hit_marker_is_critical else (12.0 if _hit_marker_is_kill else 10.0)
		var w: float = 3.1 if _hit_marker_is_critical else (2.6 if _hit_marker_is_kill else 2.0)
		if _hit_marker_is_critical:
			hm_col = Color(1.0, 0.71, 0.20, alpha)
		draw_line(center + Vector2(-outer, -outer), center + Vector2(-inner, -inner), hm_col, w)
		draw_line(center + Vector2(inner, inner), center + Vector2(outer, outer), hm_col, w)
		draw_line(center + Vector2(outer, -outer), center + Vector2(inner, -inner), hm_col, w)
		draw_line(center + Vector2(-inner, inner), center + Vector2(-outer, outer), hm_col, w)
		if _hit_marker_is_critical:
			var d: float = 7.5
			var diamond := PackedVector2Array([
				center + Vector2(0.0, -d),
				center + Vector2(d, 0.0),
				center + Vector2(0.0, d),
				center + Vector2(-d, 0.0),
				center + Vector2(0.0, -d),
			])
			draw_polyline(diamond, hm_col, 1.8)

	# Anel de interação (reparo/revive), recarga ou alerta periférico de pouca munição
	if _local_player.interaction_progress > 0.01:
		draw_arc(center, 18.0, -PI * 0.5, -PI * 0.5 + TAU * _local_player.interaction_progress, 28, FrontlineTheme.ACCENT_GREEN, 2.6)
	elif _local_player.is_reloading:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.015)
		draw_arc(center, 16.0, 0.0, TAU, 24, Color(FrontlineTheme.ACCENT_AMBER.r, FrontlineTheme.ACCENT_AMBER.g, FrontlineTheme.ACCENT_AMBER.b, 0.4 + pulse * 0.5), 2.0)
	elif not (is_fps and _local_player.active_weapon_index == 3 and sniper_alpha > 0.04) and HUDUI.is_low_ammo(_local_player.ammo_in_mag, _local_player.max_ammo):
		var ammo_pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012)
		draw_arc(center, 22.0, PI * 0.28, PI * 0.72, 16, Color(1.0, 0.28, 0.22, 0.35 + ammo_pulse * 0.45), 2.2)

	# Arcos laterais de Foco de Atirador (streak >= 3)
	if _local_player.marksman_streak >= 3 and not (is_fps and _local_player.active_weapon_index == 3 and sniper_alpha > 0.04):
		var frac: float = clampf(float(_local_player.marksman_streak) / float(PlayerSoldier.MARKSMAN_MAX_STACKS), 0.35, 1.0)
		var span: float = lerpf(0.28, 0.58, frac)
		var mk_col: Color = Color(0.42, 0.96, 1.0, 0.72) if _local_player.marksman_streak >= PlayerSoldier.MARKSMAN_MAX_STACKS else Color(1.0, 0.80, 0.24, 0.58)
		draw_arc(center, 25.0, -span, span, 14, mk_col, 1.8)
		draw_arc(center, 25.0, PI - span, PI + span, 14, mk_col, 1.8)


func _draw_sniper_scope_overlay(center: Vector2, alpha: float, assist_on: bool) -> void:
	var lens_r: float = minf(size.x, size.y) * 0.43
	var outer_r: float = maxf(size.length() * 0.75, lens_r + 120.0)
	var mask_col := Color(0.012, 0.016, 0.022, 0.96 * alpha)
	var segs: int = 64
	for i: int in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var d0 := Vector2(cos(a0), sin(a0))
		var d1 := Vector2(cos(a1), sin(a1))
		var quad := PackedVector2Array([
			center + d0 * lens_r,
			center + d0 * outer_r,
			center + d1 * outer_r,
			center + d1 * lens_r,
		])
		draw_colored_polygon(quad, mask_col)

	# Aro óptico e sombra interna sutil mantendo o centro 100% transparente
	draw_arc(center, lens_r - 5.0, 0.0, TAU, 64, Color(0.01, 0.015, 0.02, 0.55 * alpha), 10.0)
	draw_arc(center, lens_r, 0.0, TAU, 64, Color(0.18, 0.24, 0.30, 0.95 * alpha), 4.0)
	draw_arc(center, lens_r + 2.0, 0.0, TAU, 64, Color(0.24, 0.82, 0.96, 0.42 * alpha), 1.4)

	# Retícula balística Mil-Dot (linhas grossas periféricas + fios ultrafinos no centro)
	var wire_col := Color(0.04, 0.06, 0.08, 0.88 * alpha)
	var cyan_hair := Color(0.32, 0.92, 1.0, 0.78 * alpha)
	var post_start: float = lens_r * 0.44
	draw_line(center - Vector2(lens_r, 0.0), center - Vector2(post_start, 0.0), wire_col, 4.2)
	draw_line(center + Vector2(post_start, 0.0), center + Vector2(lens_r, 0.0), wire_col, 4.2)
	draw_line(center - Vector2(0.0, lens_r), center - Vector2(0.0, post_start), wire_col, 4.2)
	draw_line(center + Vector2(0.0, post_start), center + Vector2(0.0, lens_r), wire_col, 4.2)

	draw_line(center - Vector2(post_start, 0.0), center - Vector2(6.0, 0.0), cyan_hair, 1.1)
	draw_line(center + Vector2(6.0, 0.0), center + Vector2(post_start, 0.0), cyan_hair, 1.1)
	draw_line(center - Vector2(0.0, post_start), center - Vector2(0.0, 6.0), cyan_hair, 1.1)
	draw_line(center + Vector2(0.0, 6.0), center + Vector2(0.0, post_start), cyan_hair, 1.1)

	for m_i: int in range(1, 5):
		var step_px: float = float(m_i) * 24.0
		if step_px < post_start - 8.0:
			draw_line(center + Vector2(-step_px, -3.5), center + Vector2(-step_px, 3.5), cyan_hair, 1.2)
			draw_line(center + Vector2(step_px, -3.5), center + Vector2(step_px, 3.5), cyan_hair, 1.2)
			draw_line(center + Vector2(-3.5, -step_px), center + Vector2(3.5, -step_px), cyan_hair, 1.2)
			var drop_w: float = 4.5 + float(m_i) * 2.5
			draw_line(center + Vector2(-drop_w, step_px), center + Vector2(drop_w, step_px), cyan_hair, 1.3)

	var dot_col := Color(0.35, 1.0, 0.65, alpha) if assist_on else Color(1.0, 0.24, 0.18, alpha)
	draw_circle(center, 2.1, dot_col)

	var mag: float = _local_player.get_sniper_zoom_magnification()
	var z_idx: int = _local_player.sniper_zoom_index
	var ruler_x: float = center.x + lens_r * 0.66
	var ruler_top: float = center.y - 44.0
	var ruler_bot: float = center.y + 44.0
	draw_line(Vector2(ruler_x, ruler_top), Vector2(ruler_x, ruler_bot), Color(0.24, 0.72, 0.88, 0.45 * alpha), 1.4)
	for zi: int in range(PlayerSoldier.SNIPER_ZOOM_LEVELS.size()):
		var t_z: float = float(zi) / float(PlayerSoldier.SNIPER_ZOOM_LEVELS.size() - 1)
		var zy: float = lerpf(ruler_bot, ruler_top, t_z)
		var active_z: bool = (zi == z_idx)
		var tick_col := Color(0.28, 0.96, 1.0, 0.96 * alpha) if active_z else Color(0.55, 0.72, 0.82, 0.48 * alpha)
		draw_line(Vector2(ruler_x - (8.0 if active_z else 4.0), zy), Vector2(ruler_x + (6.0 if active_z else 4.0), zy), tick_col, 2.2 if active_z else 1.2)
		if active_z:
			draw_circle(Vector2(ruler_x - 12.0, zy), 2.5, tick_col)

	var font: Font = ThemeDB.fallback_font
	if font != null:
		draw_string(font, center + Vector2(lens_r * 0.28, lens_r * 0.68), "%.1fx • RAIL-OPTIC" % mag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.35, 0.92, 1.0, 0.82 * alpha))
		var zoom_hint: String = "[D-PAD ▲▼] ZOOM" if InputDeviceManager.is_using_gamepad() else "[SCROLL] ZOOM"
		draw_string(font, center + Vector2(-58.0, lens_r * 0.86), zoom_hint, HORIZONTAL_ALIGNMENT_CENTER, 116.0, 10, Color(0.75, 0.88, 0.96, 0.72 * alpha))
