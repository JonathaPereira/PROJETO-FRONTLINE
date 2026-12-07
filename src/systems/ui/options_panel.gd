class_name OptionsPanel
extends PanelContainer
## Menu de Opções completo (Áudio Master/SFX, Sensibilidade do Controle, Deadzone, Aim Assist e Tela Cheia)
## 100% navegável via Controle Xbox ou Mouse/Teclado (DEC-016).

signal closed

var _master_val_lbl: Label = null
var _mute_btn: Button = null
var _music_val_lbl: Label = null
var _sfx_val_lbl: Label = null
var _aim_sens_lbl: Label = null
var _move_sens_lbl: Label = null
var _deadzone_lbl: Label = null
var _assist_toggle_btn: Button = null
var _assist_str_btn: Button = null
var _zoom_val_lbl: Label = null
var _cam_mode_btn: Button = null
var _fps_sens_lbl: Label = null
var _fps_fov_lbl: Label = null
var _fps_pad_sens_lbl: Label = null
var _fps_bob_btn: Button = null
var _telemetry_btn: Button = null
var _fullscreen_btn: Button = null
var _first_focus_btn: Button = null
var _close_btn: Button = null


func _ready() -> void:
	visible = false
	theme = FrontlineTheme.build_theme()
	add_theme_stylebox_override(
		"panel",
		FrontlineTheme.make_panel_style(Color(0.04, 0.06, 0.10, 0.98), FrontlineTheme.ACCENT_CYAN, 2, 6, 24, 20)
	)
	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(700, 620)
	offset_left = -350.0
	offset_top = -310.0
	offset_right = 350.0
	offset_bottom = 310.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH

	_build_ui()
	_refresh_values()


func open_panel() -> void:
	_refresh_values()
	visible = true
	if _first_focus_btn != null:
		_first_focus_btn.grab_focus()


func close_panel() -> void:
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_panel()
	elif event is InputEventJoypadButton and event.pressed:
		var jb := event as InputEventJoypadButton
		if jb.button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			close_panel()


func _build_ui() -> void:
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	add_child(vbox)

	var title := Label.new()
	title.text = "OPÇÕES TÁTICAS — ÁUDIO, CONTROLE E VÍDEO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = FrontlineTheme.ACCENT_AMBER
	vbox.add_child(title)

	var sep1 := HSeparator.new()
	vbox.add_child(sep1)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	vbox.add_child(scroll)

	var list_box := VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 8)
	scroll.add_child(list_box)

	# 1. Volume Master + Mute
	var master_res: Dictionary = _add_stepper_row(list_box, "Volume Geral (Master):", func() -> void:
		SaveManager.set_setting("master_volume", clampf(AudioManager.master_volume_linear - 0.10, 0.0, 1.0))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("master_volume", clampf(AudioManager.master_volume_linear + 0.10, 0.0, 1.0))
		_refresh_values()
	)
	_master_val_lbl = master_res["value"]
	_first_focus_btn = master_res["minus"]

	_mute_btn = Button.new()
	_mute_btn.custom_minimum_size = Vector2(120, 0)
	_mute_btn.pressed.connect(func() -> void:
		AudioManager.toggle_mute()
		SaveManager.save_audio_settings()
		_refresh_values()
	)
	(master_res["row"] as HBoxContainer).add_child(_mute_btn)

	# 1B. Volume da Música
	var mus_res: Dictionary = _add_stepper_row(list_box, "Volume da Música:", func() -> void:
		SaveManager.set_setting("music_volume", clampf(SaveManager.get_music_volume() - 0.10, 0.0, 1.0))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("music_volume", clampf(SaveManager.get_music_volume() + 0.10, 0.0, 1.0))
		_refresh_values()
	)
	_music_val_lbl = mus_res["value"]

	# 2. Volume SFX
	var sfx_res: Dictionary = _add_stepper_row(list_box, "Volume dos Efeitos (SFX):", func() -> void:
		SaveManager.set_setting("sfx_volume", clampf(SaveManager.get_sfx_volume() - 0.10, 0.0, 1.0))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("sfx_volume", clampf(SaveManager.get_sfx_volume() + 0.10, 0.0, 1.0))
		_refresh_values()
	)
	_sfx_val_lbl = sfx_res["value"]

	# 3. Sensibilidade Mira Controle
	var aim_res: Dictionary = _add_stepper_row(list_box, "Sensibilidade da Mira (Controle):", func() -> void:
		SaveManager.set_setting("gamepad_aim_sensitivity", clampf(SaveManager.get_gamepad_aim_sensitivity() - 0.15, 0.4, 2.0))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("gamepad_aim_sensitivity", clampf(SaveManager.get_gamepad_aim_sensitivity() + 0.15, 0.4, 2.0))
		_refresh_values()
	)
	_aim_sens_lbl = aim_res["value"]

	# 4. Sensibilidade Movimento Soldado
	var move_res: Dictionary = _add_stepper_row(list_box, "Sensibilidade de Movimento (Controle):", func() -> void:
		SaveManager.set_setting("gamepad_move_sensitivity", clampf(SaveManager.get_gamepad_move_sensitivity() - 0.10, 0.6, 1.4))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("gamepad_move_sensitivity", clampf(SaveManager.get_gamepad_move_sensitivity() + 0.10, 0.6, 1.4))
		_refresh_values()
	)
	_move_sens_lbl = move_res["value"]

	# 5. Zona Morta Analógico
	var dz_res: Dictionary = _add_stepper_row(list_box, "Zona Morta dos Analógicos:", func() -> void:
		SaveManager.set_setting("gamepad_deadzone", clampf(SaveManager.get_gamepad_deadzone() - 0.03, 0.10, 0.35))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("gamepad_deadzone", clampf(SaveManager.get_gamepad_deadzone() + 0.03, 0.10, 0.35))
		_refresh_values()
	)
	_deadzone_lbl = dz_res["value"]

	# 6. Aim Assist (Toggle + Intensidade)
	var assist_row := HBoxContainer.new()
	assist_row.add_theme_constant_override("separation", 10)
	list_box.add_child(assist_row)

	var assist_lbl := Label.new()
	assist_lbl.text = "Auxílio de Mira Suave (Controle):"
	assist_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	assist_row.add_child(assist_lbl)

	_assist_toggle_btn = Button.new()
	_assist_toggle_btn.custom_minimum_size = Vector2(140, 0)
	_assist_toggle_btn.pressed.connect(func() -> void:
		SaveManager.set_setting("aim_assist_enabled", not SaveManager.is_aim_assist_enabled())
		_refresh_values()
	)
	assist_row.add_child(_assist_toggle_btn)

	_assist_str_btn = Button.new()
	_assist_str_btn.custom_minimum_size = Vector2(150, 0)
	_assist_str_btn.pressed.connect(func() -> void:
		var cur: float = SaveManager.get_aim_assist_strength()
		var nxt: float = 0.55 if cur < 0.45 else (0.85 if cur < 0.70 else 0.35)
		SaveManager.set_setting("aim_assist_strength", nxt)
		_refresh_values()
	)
	assist_row.add_child(_assist_str_btn)

	# 7. Zoom da Câmera
	var zoom_res: Dictionary = _add_stepper_row(list_box, "Zoom da Câmera (Tático ↔ Perto):", func() -> void:
		var nxt_z: float = clampf(SaveManager.get_camera_zoom() - 0.10, 0.55, 1.40)
		SaveManager.set_setting("camera_zoom", nxt_z)
		_apply_live_camera_zoom(nxt_z)
		_refresh_values()
	, func() -> void:
		var nxt_z: float = clampf(SaveManager.get_camera_zoom() + 0.10, 0.55, 1.40)
		SaveManager.set_setting("camera_zoom", nxt_z)
		_apply_live_camera_zoom(nxt_z)
		_refresh_values()
	)
	_zoom_val_lbl = zoom_res["value"]

	# 7B. Modo de Câmera (Isométrica 3D vs FPS) + Sensibilidade & FOV FPS
	var cm_row := HBoxContainer.new()
	cm_row.add_theme_constant_override("separation", 10)
	list_box.add_child(cm_row)

	var cm_lbl := Label.new()
	cm_lbl.text = "Modo de Câmera em Campo:"
	cm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cm_row.add_child(cm_lbl)

	_cam_mode_btn = Button.new()
	_cam_mode_btn.custom_minimum_size = Vector2(220, 0)
	_cam_mode_btn.pressed.connect(func() -> void:
		var nxt_mode: String = "isometric" if SaveManager.is_fps_camera_mode() else "fps"
		SaveManager.set_setting("camera_mode", nxt_mode)
		_apply_live_camera_mode(nxt_mode)
		_refresh_values()
	)
	cm_row.add_child(_cam_mode_btn)

	var fps_sens_res: Dictionary = _add_stepper_row(list_box, "Sensibilidade FPS (Mouse):", func() -> void:
		SaveManager.set_setting("fps_mouse_sensitivity", clampf(SaveManager.get_fps_mouse_sensitivity() - 0.15, 0.4, 2.0))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("fps_mouse_sensitivity", clampf(SaveManager.get_fps_mouse_sensitivity() + 0.15, 0.4, 2.0))
		_refresh_values()
	)
	_fps_sens_lbl = fps_sens_res["value"]

	var fps_pad_res: Dictionary = _add_stepper_row(list_box, "Sensibilidade FPS (Controle):", func() -> void:
		SaveManager.set_setting("fps_gamepad_sensitivity", clampf(SaveManager.get_fps_gamepad_sensitivity() - 0.15, 0.4, 2.0))
		_refresh_values()
	, func() -> void:
		SaveManager.set_setting("fps_gamepad_sensitivity", clampf(SaveManager.get_fps_gamepad_sensitivity() + 0.15, 0.4, 2.0))
		_refresh_values()
	)
	_fps_pad_sens_lbl = fps_pad_res["value"]

	var fps_fov_res: Dictionary = _add_stepper_row(list_box, "Campo de Visão FPS (FOV):", func() -> void:
		var nxt_fov: float = clampf(SaveManager.get_fps_fov() - 3.0, 70.0, 105.0)
		SaveManager.set_setting("fps_fov", nxt_fov)
		_apply_live_fps_fov(nxt_fov)
		_refresh_values()
	, func() -> void:
		var nxt_fov: float = clampf(SaveManager.get_fps_fov() + 3.0, 70.0, 105.0)
		SaveManager.set_setting("fps_fov", nxt_fov)
		_apply_live_fps_fov(nxt_fov)
		_refresh_values()
	)
	_fps_fov_lbl = fps_fov_res["value"]

	var bob_row := HBoxContainer.new()
	bob_row.add_theme_constant_override("separation", 10)
	list_box.add_child(bob_row)

	var bob_lbl := Label.new()
	bob_lbl.text = "Balanço da Arma / Conforto FPS:"
	bob_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bob_row.add_child(bob_lbl)

	_fps_bob_btn = Button.new()
	_fps_bob_btn.custom_minimum_size = Vector2(220, 0)
	_fps_bob_btn.pressed.connect(func() -> void:
		SaveManager.set_setting("fps_head_bob_enabled", not SaveManager.is_fps_head_bob_enabled())
		_refresh_values()
	)
	bob_row.add_child(_fps_bob_btn)

	# 7b. Telemetria FPS / Ping
	var tel_row := HBoxContainer.new()
	tel_row.add_theme_constant_override("separation", 10)
	list_box.add_child(tel_row)

	var tel_lbl := Label.new()
	tel_lbl.text = "Telemetria (FPS / Ping):"
	tel_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tel_row.add_child(tel_lbl)

	_telemetry_btn = Button.new()
	_telemetry_btn.custom_minimum_size = Vector2(220, 0)
	_telemetry_btn.pressed.connect(func() -> void:
		SaveManager.set_setting("show_perf_telemetry", not SaveManager.is_perf_telemetry_enabled())
		_refresh_values()
	)
	tel_row.add_child(_telemetry_btn)

	# 8. Tela Cheia
	var vid_row := HBoxContainer.new()
	vid_row.add_theme_constant_override("separation", 10)
	list_box.add_child(vid_row)

	var vid_lbl := Label.new()
	vid_lbl.text = "Modo de Exibição:"
	vid_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vid_row.add_child(vid_lbl)

	_fullscreen_btn = Button.new()
	_fullscreen_btn.custom_minimum_size = Vector2(220, 0)
	_fullscreen_btn.pressed.connect(func() -> void:
		var fs: bool = InputDeviceManager.toggle_fullscreen()
		SaveManager.set_setting("fullscreen", fs)
		_refresh_values()
	)
	vid_row.add_child(_fullscreen_btn)

	var sep2 := HSeparator.new()
	vbox.add_child(sep2)

	var hint := Label.new()
	hint.text = "Controle Xbox: [D-Pad ▲/▼] Navegar | [A] Alterar | [B] Voltar"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = FrontlineTheme.TEXT_MUTED
	vbox.add_child(hint)

	var bottom_row := HBoxContainer.new()
	bottom_row.add_theme_constant_override("separation", 12)
	vbox.add_child(bottom_row)

	var reset_btn := Button.new()
	reset_btn.text = "RESTAURAR PADRÕES"
	reset_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset_btn.pressed.connect(func() -> void:
		SaveManager.reset_settings_to_default()
		_refresh_values()
	)
	bottom_row.add_child(reset_btn)

	_close_btn = Button.new()
	_close_btn.text = "SALVAR E FECHAR [B]"
	_close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_close_btn.pressed.connect(close_panel)
	bottom_row.add_child(_close_btn)


func _add_stepper_row(parent: VBoxContainer, label_txt: String, on_minus: Callable, on_plus: Callable) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var minus_btn := Button.new()
	minus_btn.text = " - "
	minus_btn.custom_minimum_size = Vector2(46, 0)
	minus_btn.pressed.connect(on_minus)
	row.add_child(minus_btn)

	var val_lbl := Label.new()
	val_lbl.custom_minimum_size = Vector2(68, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(val_lbl)

	var plus_btn := Button.new()
	plus_btn.text = " + "
	plus_btn.custom_minimum_size = Vector2(46, 0)
	plus_btn.pressed.connect(on_plus)
	row.add_child(plus_btn)

	return {"row": row, "value": val_lbl, "minus": minus_btn, "plus": plus_btn}


func _apply_live_camera_zoom(zoom_val: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var local_id: int = NetworkManager.get_local_peer_id()
	for node: Node in tree.get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p != null and p.peer_id == local_id:
			p.set_camera_zoom(zoom_val)


func _apply_live_camera_mode(mode_str: String) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var local_id: int = NetworkManager.get_local_peer_id()
	var mode_enum: int = PlayerSoldier.CameraMode.FPS if mode_str == "fps" else PlayerSoldier.CameraMode.ISOMETRIC
	for node: Node in tree.get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p != null and p.peer_id == local_id:
			p.set_camera_mode(mode_enum, false)


func _apply_live_fps_fov(fov_val: float) -> void:
	var tree := get_tree()
	if tree == null:
		return
	var local_id: int = NetworkManager.get_local_peer_id()
	for node: Node in tree.get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p != null and p.peer_id == local_id:
			p.set_fps_fov(fov_val)


func _refresh_values() -> void:
	if _master_val_lbl != null:
		_master_val_lbl.text = "%d%%" % roundi(AudioManager.master_volume_linear * 100.0)
	if _mute_btn != null:
		_mute_btn.text = "MUDO: SIM" if AudioManager.is_muted else "MUDO: NÃO"
	if _music_val_lbl != null:
		_music_val_lbl.text = "%d%%" % roundi(SaveManager.get_music_volume() * 100.0)
	if _sfx_val_lbl != null:
		_sfx_val_lbl.text = "%d%%" % roundi(SaveManager.get_sfx_volume() * 100.0)
	if _aim_sens_lbl != null:
		_aim_sens_lbl.text = "%d%%" % roundi(SaveManager.get_gamepad_aim_sensitivity() * 100.0)
	if _move_sens_lbl != null:
		_move_sens_lbl.text = "%d%%" % roundi(SaveManager.get_gamepad_move_sensitivity() * 100.0)
	if _deadzone_lbl != null:
		_deadzone_lbl.text = "%d%%" % roundi(SaveManager.get_gamepad_deadzone() * 100.0)
	if _zoom_val_lbl != null:
		_zoom_val_lbl.text = "%d%%" % roundi(SaveManager.get_camera_zoom() * 100.0)
	if _cam_mode_btn != null:
		var is_fps: bool = SaveManager.is_fps_camera_mode()
		_cam_mode_btn.text = "FPS (1ª PESSOA)" if is_fps else "ISOMÉTRICA 3D"
		_cam_mode_btn.modulate = FrontlineTheme.ACCENT_AMBER if is_fps else FrontlineTheme.ACCENT_CYAN
	if _fps_sens_lbl != null:
		_fps_sens_lbl.text = "%d%%" % roundi(SaveManager.get_fps_mouse_sensitivity() * 100.0)
	if _fps_pad_sens_lbl != null:
		_fps_pad_sens_lbl.text = "%d%%" % roundi(SaveManager.get_fps_gamepad_sensitivity() * 100.0)
	if _fps_fov_lbl != null:
		_fps_fov_lbl.text = "%d°" % roundi(SaveManager.get_fps_fov())
	if _fps_bob_btn != null:
		var bob_on: bool = SaveManager.is_fps_head_bob_enabled()
		_fps_bob_btn.text = "ATIVO (DINÂMICO)" if bob_on else "DESLIGADO (CONFORTO)"
		_fps_bob_btn.modulate = FrontlineTheme.ACCENT_GREEN if bob_on else FrontlineTheme.ACCENT_CYAN
	if _telemetry_btn != null:
		var tel_on: bool = SaveManager.is_perf_telemetry_enabled()
		_telemetry_btn.text = "EXIBIR (FPS / MS)" if tel_on else "OCULTA"
		_telemetry_btn.modulate = FrontlineTheme.ACCENT_GREEN if tel_on else FrontlineTheme.TEXT_MUTED
	if _assist_toggle_btn != null:
		var on: bool = SaveManager.is_aim_assist_enabled()
		_assist_toggle_btn.text = "ATIVADO" if on else "DESLIGADO"
		_assist_toggle_btn.modulate = FrontlineTheme.ACCENT_GREEN if on else FrontlineTheme.TEXT_MUTED
	if _assist_str_btn != null:
		var st: float = SaveManager.get_aim_assist_strength()
		var tier: String = "SUAVE" if st < 0.45 else ("MÉDIO" if st < 0.70 else "FORTE")
		_assist_str_btn.text = "NÍVEL: %s" % tier
		_assist_str_btn.disabled = not SaveManager.is_aim_assist_enabled()
	if _fullscreen_btn != null:
		_fullscreen_btn.text = "TELA CHEIA: SIM" if InputDeviceManager.is_fullscreen() else "TELA CHEIA: NÃO"
