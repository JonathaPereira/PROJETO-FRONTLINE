class_name WeaponWheelOverlay
extends Control
## Suspende os comandos de combate enquanto o jogador escolhe armas ou equipamento.

const WHEEL_RADIUS_OUTER: float = 206.0
const WHEEL_RADIUS_INNER: float = 70.0
const SECTOR_GAP_RAD: float = 0.045
const OPEN_KEYS: Array[Key] = [KEY_TAB, KEY_CAPSLOCK, KEY_QUOTELEFT]

var _match_world: MatchWorld = null
var _minimap: TacticalMinimap = null
var _is_open: bool = false
var _pending_mouse_button: MouseButton = MOUSE_BUTTON_NONE
var _open_key: Key = KEY_NONE
var _hovered_idx: int = -1
var _selection_from_steps: bool = false
var _sectors: Array[Dictionary] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func bind_systems(mw: MatchWorld, minimap: TacticalMinimap) -> void:
	_match_world = mw
	_minimap = minimap


func is_wheel_open() -> bool:
	return _is_open


func set_wheel_open(open_now: bool, confirm: bool = true) -> void:
	if _is_open == open_now:
		return
	var player: PlayerSoldier = _match_world.get_local_player() if is_instance_valid(_match_world) else null
	if open_now and (player == null or player.life_state != PlayerSoldier.LifeState.ALIVE or InputDeviceManager.is_gameplay_input_blocked()):
		return
	_is_open = open_now
	InputDeviceManager.weapon_wheel_open = open_now
	visible = open_now
	_pending_mouse_button = MOUSE_BUTTON_NONE
	if open_now:
		_rebuild_sectors(player)
		_hovered_idx = -1
		_selection_from_steps = false
		if not DisplayServer.get_name().to_lower().contains("headless"):
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			get_viewport().warp_mouse(size * 0.5)
		AudioManager.play_sfx(&"ui_click", 0.03)
		queue_redraw()
	else:
		_open_key = KEY_NONE
		if player != null:
			if confirm and player.life_state == PlayerSoldier.LifeState.ALIVE and not InputDeviceManager.ui_modal_open:
				_commit_hovered_selection(player)
			player._sync_fps_mouse_capture()


func _process(_delta: float) -> void:
	if not _is_open:
		return
	var player: PlayerSoldier = _match_world.get_local_player() if is_instance_valid(_match_world) else null
	if InputDeviceManager.ui_modal_open or player == null or player.life_state != PlayerSoldier.LifeState.ALIVE:
		set_wheel_open(false, false)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and _is_open:
		set_wheel_open(false, false)


func _exit_tree() -> void:
	if _is_open:
		InputDeviceManager.weapon_wheel_open = false


func _input(event: InputEvent) -> void:
	if _match_world == null:
		return
	if InputMap.has_action(&"weapon_wheel"):
		if event.is_action_pressed(&"weapon_wheel", false) and not _is_open:
			if event is InputEventKey or event is InputEventMouseButton:
				InputDeviceManager._set_input_mode(InputDeviceManager.InputMode.KEYBOARD_MOUSE)
			set_wheel_open(true)
			get_viewport().set_input_as_handled()
			return
		elif event.is_action_released(&"weapon_wheel") and _is_open and _pending_mouse_button == MOUSE_BUTTON_NONE:
			set_wheel_open(false)
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey:
		var key: Key = event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode
		if _is_open and event.pressed:
			match key:
				KEY_LEFT, KEY_UP:
					_step_selection(-1)
				KEY_RIGHT, KEY_DOWN:
					_step_selection(1)
	if not _is_open:
		return
	if event is InputEventMouseMotion:
		_update_hovered_from_offset(event.position - size * 0.5)
	elif event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_step_selection(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				if event.pressed and _pending_mouse_button == MOUSE_BUTTON_NONE:
					_pending_mouse_button = event.button_index
				elif not event.pressed and _pending_mouse_button == event.button_index:
					set_wheel_open(false, event.button_index == MOUSE_BUTTON_LEFT)
	get_viewport().set_input_as_handled()


func _step_selection(direction: int) -> void:
	if _sectors.is_empty():
		return
	var index: int = _hovered_idx
	if index < 0:
		index = -1 if direction > 0 else 0
	_hovered_idx = posmod(index + direction, _sectors.size())
	_selection_from_steps = true
	queue_redraw()


func _rebuild_sectors(lp: PlayerSoldier) -> void:
	_sectors.clear()
	if lp == null:
		return
	var unlocked: Array[int] = lp.get_unlocked_weapon_indices()
	for w_idx: int in unlocked:
		var w_name: String = HUDUI.WEAPON_SHORT_NAMES[clampi(w_idx, 0, HUDUI.WEAPON_SHORT_NAMES.size() - 1)]
		var e_mode: int = lp.get_weapon_intrinsic_element(w_idx)
		if e_mode == 0 and lp.active_weapon_index == w_idx:
			e_mode = lp.weapon_element_mode
		var e_tag: String = ElementalReactionVFX.get_element_name(e_mode) if e_mode != 0 else ("PISTOLA" if w_idx == PlayerSoldier.WEAPON_PISTOL_INDEX else "PADRÃO")
		var col: Color = FPSViewmodelRig.get_element_color(e_mode, w_idx) if e_mode != 0 else HUDUI.WEAPON_ACCENT_COLORS[clampi(w_idx, 0, HUDUI.WEAPON_ACCENT_COLORS.size() - 1)]
		_sectors.append({
			"kind": &"weapon",
			"slot": w_idx,
			"title": w_name,
			"sub": e_tag,
			"active": lp.active_weapon_index == w_idx,
			"color": col,
		})

	var g_eff: int = lp.get_effective_grenade_element()
	var g_lbl: String = "AUTO (%s)" % ElementalReactionVFX.get_element_name(g_eff) if lp.grenade_element_mode == 0 else ElementalReactionVFX.get_element_name(lp.grenade_element_mode)
	_sectors.append({
		"kind": &"grenade_elem",
		"title": "GRANADA",
		"sub": g_lbl,
		"active": lp.grenade_element_mode != 0,
		"color": ElementalReactionVFX.get_element_tint(g_eff),
	})
	_sectors.append({
		"kind": &"flashlight",
		"title": "LANTERNA",
		"sub": "LIGADA" if lp.flashlight_enabled else "DESLIGADA",
		"active": lp.flashlight_enabled,
		"color": Color(0.86, 0.96, 1.0) if lp.flashlight_enabled else Color(0.55, 0.64, 0.72),
	})
	_sectors.append({
		"kind": &"bioscan",
		"title": "SCANNER",
		"sub": "APARELHO DE MÃO",
		"active": false,
		"color": Color(0.24, 0.96, 0.72),
	})


func _update_hovered_from_offset(offset: Vector2) -> void:
	if _sectors.is_empty() or offset.length_squared() < 32.0 * 32.0:
		if not _selection_from_steps:
			_hovered_idx = -1
	else:
		_selection_from_steps = false
		var step: float = TAU / float(_sectors.size())
		var angle: float = fposmod(offset.angle() + PI * 0.5 + step * 0.5, TAU)
		_hovered_idx = mini(floori(angle / step), _sectors.size() - 1)
	queue_redraw()


func _commit_hovered_selection(lp: PlayerSoldier) -> void:
	if lp == null or _hovered_idx < 0 or _hovered_idx >= _sectors.size():
		return
	var sec: Dictionary = _sectors[_hovered_idx]
	match sec.get("kind", &""):
		&"weapon":
			lp.select_weapon_from_wheel(int(sec.get("slot", 0)))
		&"grenade_elem":
			lp.cycle_grenade_element()
		&"flashlight":
			lp.toggle_flashlight()
		&"bioscan":
			if _minimap != null:
				_minimap.trigger_bio_scanner_pulse(true)


func get_sector_count() -> int:
	return _sectors.size()


func _draw() -> void:
	if not _is_open or _sectors.is_empty():
		return
	var center: Vector2 = size * 0.5
	var count: int = _sectors.size()
	var step: float = TAU / float(count)
	var disp_f: Font = FrontlineTheme.get_display_font()
	var font: Font = disp_f if disp_f != null else ThemeDB.fallback_font

	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.04, 0.36))
	draw_circle(center, WHEEL_RADIUS_OUTER + 16.0, Color(0.02, 0.04, 0.06, 0.83))
	draw_arc(center, WHEEL_RADIUS_OUTER + 14.0, 0.0, TAU, 72, Color(0.28, 0.76, 0.94, 0.42), 1.5)

	for i: int in range(count):
		var sec: Dictionary = _sectors[i]
		var mid_a: float = -PI * 0.5 + float(i) * step
		var a0: float = mid_a - (step - SECTOR_GAP_RAD) * 0.5
		var a1: float = mid_a + (step - SECTOR_GAP_RAD) * 0.5
		var col: Color = sec.get("color", FrontlineTheme.ACCENT_CYAN)
		var is_hov: bool = (i == _hovered_idx)
		var is_act: bool = bool(sec.get("active", false))

		var r_out: float = WHEEL_RADIUS_OUTER + (10.0 if is_hov else 0.0)
		var fill_col := Color(col.r * 0.34, col.g * 0.34, col.b * 0.40, 0.92) if is_hov else (
			Color(col.r * 0.16, col.g * 0.18, col.b * 0.22, 0.86) if is_act else Color(0.05, 0.08, 0.12, 0.84)
		)
		var border_col := col if (is_hov or is_act) else Color(col.r, col.g, col.b, 0.52)
		_draw_annular_wedge(center, WHEEL_RADIUS_INNER, r_out, a0, a1, fill_col, border_col, 2.2 if is_hov else 1.2)

		var mid_r: float = (WHEEL_RADIUS_INNER + r_out) * 0.5
		var label_pos: Vector2 = center + Vector2(cos(mid_a), sin(mid_a)) * mid_r
		if font != null:
			var t_str: String = str(sec.get("title", ""))
			var s_str: String = str(sec.get("sub", ""))
			var t_w: float = font.get_string_size(t_str, HORIZONTAL_ALIGNMENT_CENTER, -1, 16).x
			var s_w: float = font.get_string_size(s_str, HORIZONTAL_ALIGNMENT_CENTER, -1, 12).x
			draw_string(font, label_pos + Vector2(-t_w * 0.5, -2.0), t_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.96, 0.98, 1.0))
			draw_string(font, label_pos + Vector2(-s_w * 0.5, 14.0), s_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)

	# Cubo central com resumo
	draw_circle(center, WHEEL_RADIUS_INNER - 5.0, Color(0.03, 0.06, 0.09, 0.95))
	draw_arc(center, WHEEL_RADIUS_INNER - 5.0, 0.0, TAU, 48, FrontlineTheme.ACCENT_CYAN, 1.8)
	if font != null:
		var hub_txt: String = str(_sectors[_hovered_idx].get("title", "")) if (_hovered_idx >= 0 and _hovered_idx < count) else "ARSENAL"
		var hub_sub: String = str(_sectors[_hovered_idx].get("sub", "")) if (_hovered_idx >= 0 and _hovered_idx < count) else "ESCOLHA UMA OPÇÃO"
		var hw: float = font.get_string_size(hub_txt, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x
		var sw: float = font.get_string_size(hub_sub, HORIZONTAL_ALIGNMENT_CENTER, -1, 10).x
		draw_string(font, center + Vector2(-hw * 0.5, -2.0), hub_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.96, 0.98, 1.0))
		draw_string(font, center + Vector2(-sw * 0.5, 13.0), hub_sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.62, 0.84, 0.94))
		var nav_hint: String = "Mouse, rolagem ou setas para escolher"
		var action_hint: String = "Solte a tecla ou clique para aplicar   •   Botão direito cancela"
		for hint: String in [nav_hint, action_hint]:
			var width: float = font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var height: float = WHEEL_RADIUS_OUTER + (39.0 if hint == nav_hint else 60.0)
			draw_string(font, center + Vector2(-width * 0.5, height), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, FrontlineTheme.TEXT_MAIN)


func _draw_annular_wedge(center: Vector2, r_in: float, r_out: float, a0: float, a1: float, fill: Color, border: Color, border_w: float) -> void:
	var segs: int = 18
	var pts := PackedVector2Array()
	for i: int in range(segs + 1):
		var a: float = lerpf(a0, a1, float(i) / float(segs))
		pts.append(center + Vector2(cos(a), sin(a)) * r_out)
	for i: int in range(segs, -1, -1):
		var a: float = lerpf(a0, a1, float(i) / float(segs))
		pts.append(center + Vector2(cos(a), sin(a)) * r_in)
	draw_colored_polygon(pts, fill)
	var loop := PackedVector2Array(pts)
	loop.append(pts[0])
	draw_polyline(loop, border, border_w)
