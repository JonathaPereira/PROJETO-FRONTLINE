class_name SettingsContentView
extends VBoxContainer
## Painel completo de Configurações em 4 abas (GRÁFICOS, ÁUDIO, SENSIBILIDADE, CONTROLES PC + XBOX).
## Reutilizado tanto no MainMenu quanto no menu de Pausa in-game (OptionsPanel) com visual tático #D99B38.

signal close_requested

const AMBER_HEX := Color("#D99B38")
const AMBER_BRIGHT := Color("#F4C46A")
const AMBER_TITLE := Color("#D6BE8E")
const ROW_BG := Color(0.075, 0.084, 0.094, 0.74)
const BORDER_SUBTLE := Color(1.0, 1.0, 1.0, 0.16)
const TEXT_WHITE := Color(0.95, 0.96, 0.97, 1.0)
const TEXT_DIM := Color(0.68, 0.72, 0.75, 1.0)

var settings_title_lbl: Label = null
var close_btn: Button = null
var tab_graphics_btn: Button = null
var tab_audio_btn: Button = null
var tab_sens_btn: Button = null
var tab_controls_btn: Button = null

var page_graphics: VBoxContainer = null
var page_audio: VBoxContainer = null
var page_sens: VBoxContainer = null
var page_controls: VBoxContainer = null

var opt_quality: OptionButton = null
var opt_resolution: OptionButton = null
var opt_window_mode: OptionButton = null
var chk_vsync: CheckButton = null

var sld_master: HSlider = null
var lbl_master_val: Label = null
var sld_sfx: HSlider = null
var lbl_sfx_val: Label = null
var sld_music: HSlider = null
var lbl_music_val: Label = null

var sld_mouse_sens: HSlider = null
var lbl_mouse_sens_val: Label = null
var sld_pad_sens: HSlider = null
var lbl_pad_sens_val: Label = null
var chk_invert_y: CheckButton = null

var controls_list: VBoxContainer = null
var btn_reset_controls: Button = null

var _active_tab: int = 0
var _rebind_action: StringName = &""
var _rebind_mode: StringName = &"" # &"pc" ou &"xbox"
var _pc_bind_buttons: Dictionary = {} # StringName -> Button
var _xbox_bind_buttons: Dictionary = {} # StringName -> Button
var _syncing_ui: bool = false


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	theme = build_tactical_settings_theme()
	_build_ui()
	_connect_signals()
	refresh_all_values()
	select_tab(0)


static func build_tactical_settings_theme() -> Theme:
	var disp_f: Font = FrontlineTheme.get_display_font()
	var body_f: Font = FrontlineTheme.get_body_font()
	var t := Theme.new()
	t.default_font_size = 15
	if body_f != null:
		t.default_font = body_f

	var opt_norm := make_box(Color(0.06, 0.07, 0.08, 0.88), BORDER_SUBTLE, 1, 2, 12, 7)
	var opt_hover := make_box(Color(0.11, 0.12, 0.13, 0.94), AMBER_HEX, 1, 2, 12, 7)
	t.set_stylebox("normal", "OptionButton", opt_norm)
	t.set_stylebox("hover", "OptionButton", opt_hover)
	t.set_stylebox("pressed", "OptionButton", opt_hover)
	t.set_stylebox("focus", "OptionButton", opt_hover)
	t.set_color("font_color", "OptionButton", TEXT_WHITE)
	t.set_color("font_hover_color", "OptionButton", AMBER_BRIGHT)

	var popup_bg := make_box(Color(0.05, 0.06, 0.07, 0.97), AMBER_HEX, 1, 2, 8, 6)
	var popup_hover := make_box(Color(0.24, 0.17, 0.06, 0.92), AMBER_HEX, 1, 2, 8, 4)
	t.set_stylebox("panel", "PopupMenu", popup_bg)
	t.set_stylebox("hover", "PopupMenu", popup_hover)
	t.set_color("font_color", "PopupMenu", TEXT_WHITE)
	t.set_color("font_hover_color", "PopupMenu", AMBER_BRIGHT)

	var le_norm := make_box(Color(0.05, 0.06, 0.07, 0.92), BORDER_SUBTLE, 1, 2, 12, 8)
	var le_focus := make_box(Color(0.08, 0.09, 0.10, 0.96), AMBER_HEX, 1, 2, 12, 8)
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", TEXT_WHITE)

	var sld_bg := StyleBoxFlat.new()
	sld_bg.bg_color = Color(0.04, 0.05, 0.06, 0.95)
	sld_bg.border_color = Color(1.0, 1.0, 1.0, 0.20)
	sld_bg.set_border_width_all(1)
	sld_bg.set_corner_radius_all(2)
	sld_bg.content_margin_top = 8
	sld_bg.content_margin_bottom = 8

	var sld_fill := StyleBoxFlat.new()
	sld_fill.bg_color = AMBER_HEX
	sld_fill.set_corner_radius_all(1)
	sld_fill.content_margin_top = 8
	sld_fill.content_margin_bottom = 8

	var sld_fill_hl := StyleBoxFlat.new()
	sld_fill_hl.bg_color = AMBER_BRIGHT
	sld_fill_hl.set_corner_radius_all(1)
	sld_fill_hl.content_margin_top = 8
	sld_fill_hl.content_margin_bottom = 8

	t.set_stylebox("slider", "HSlider", sld_bg)
	t.set_stylebox("grabber_area", "HSlider", sld_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", sld_fill_hl)
	t.set_icon("grabber", "HSlider", _make_grabber_texture(Color(0.95, 0.95, 0.95, 1.0), Color(0.2, 0.2, 0.2, 1.0)))
	t.set_icon("grabber_highlight", "HSlider", _make_grabber_texture(AMBER_BRIGHT, AMBER_HEX))

	t.set_icon("unchecked", "CheckButton", _make_switch_texture(false))
	t.set_icon("checked", "CheckButton", _make_switch_texture(true))
	t.set_icon("unchecked_disabled", "CheckButton", _make_switch_texture(false))
	t.set_icon("checked_disabled", "CheckButton", _make_switch_texture(true))
	var empty_sb := StyleBoxEmpty.new()
	t.set_stylebox("normal", "CheckButton", empty_sb)
	t.set_stylebox("hover", "CheckButton", empty_sb)
	t.set_stylebox("pressed", "CheckButton", empty_sb)
	t.set_stylebox("focus", "CheckButton", empty_sb)
	t.set_color("font_color", "CheckButton", TEXT_WHITE)
	t.set_color("font_color", "Label", TEXT_WHITE)
	if disp_f != null:
		t.set_font("font", "TabContainer", disp_f)
	return t


func _build_ui() -> void:
	var disp_f: Font = FrontlineTheme.get_display_font()
	var sub_f: Font = FrontlineTheme.get_subheader_font()

	# Cabeçalho
	var top_bar := HBoxContainer.new()
	add_child(top_bar)
	settings_title_lbl = Label.new()
	settings_title_lbl.text = "CONFIGURAÇÕES"
	settings_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_title_lbl.add_theme_font_size_override("font_size", 30)
	settings_title_lbl.add_theme_color_override("font_color", AMBER_TITLE)
	if disp_f != null:
		settings_title_lbl.add_theme_font_override("font", disp_f)
	top_bar.add_child(settings_title_lbl)

	close_btn = Button.new()
	close_btn.text = "✕"
	close_btn.custom_minimum_size = Vector2(38, 34)
	style_action_button(close_btn, false)
	top_bar.add_child(close_btn)

	# Barra de 4 abas horizontais
	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	add_child(tabs_row)

	tab_graphics_btn = _make_tab_btn("GRÁFICOS", sub_f)
	tab_audio_btn = _make_tab_btn("ÁUDIO", sub_f)
	tab_sens_btn = _make_tab_btn("SENSIBILIDADE", sub_f)
	tab_controls_btn = _make_tab_btn("CONTROLES", sub_f)
	for tb: Button in [tab_graphics_btn, tab_audio_btn, tab_sens_btn, tab_controls_btn]:
		tabs_row.add_child(tb)

	# Área rolável das páginas
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	# --- ABA 1: GRÁFICOS ---
	page_graphics = VBoxContainer.new()
	page_graphics.add_theme_constant_override("separation", 10)
	content.add_child(page_graphics)

	opt_quality = OptionButton.new()
	opt_quality.custom_minimum_size = Vector2(220, 36)
	for q: String in SettingsManager.QUALITY_LABELS:
		opt_quality.add_item(q)
	_add_row(page_graphics, "Qualidade Gráfica", opt_quality)

	opt_resolution = OptionButton.new()
	opt_resolution.custom_minimum_size = Vector2(220, 36)
	for i: int in range(SettingsManager.RESOLUTIONS.size()):
		opt_resolution.add_item(SettingsManager.get_resolution_label(i))
	_add_row(page_graphics, "Resolução", opt_resolution)

	opt_window_mode = OptionButton.new()
	opt_window_mode.custom_minimum_size = Vector2(220, 36)
	for wm: String in SettingsManager.WINDOW_MODE_LABELS:
		opt_window_mode.add_item(wm)
	_add_row(page_graphics, "Modo de Tela", opt_window_mode)

	chk_vsync = CheckButton.new()
	_add_row(page_graphics, "V-Sync (Sincronização Vertical)", chk_vsync)

	# --- ABA 2: ÁUDIO ---
	page_audio = VBoxContainer.new()
	page_audio.visible = false
	page_audio.add_theme_constant_override("separation", 10)
	content.add_child(page_audio)

	var r_master: Dictionary = _add_slider_row(page_audio, "Volume Geral", 0.0, 100.0, 80.0, "80%")
	sld_master = r_master["slider"]
	lbl_master_val = r_master["label"]

	var r_sfx: Dictionary = _add_slider_row(page_audio, "Efeitos (SFX)", 0.0, 100.0, 85.0, "85%")
	sld_sfx = r_sfx["slider"]
	lbl_sfx_val = r_sfx["label"]

	var r_music: Dictionary = _add_slider_row(page_audio, "Música", 0.0, 100.0, 65.0, "65%")
	sld_music = r_music["slider"]
	lbl_music_val = r_music["label"]

	# --- ABA 3: SENSIBILIDADE ---
	page_sens = VBoxContainer.new()
	page_sens.visible = false
	page_sens.add_theme_constant_override("separation", 10)
	content.add_child(page_sens)

	var r_ms: Dictionary = _add_slider_row(page_sens, "Sensibilidade do Mouse", 1.0, 100.0, 26.0, "26")
	sld_mouse_sens = r_ms["slider"]
	lbl_mouse_sens_val = r_ms["label"]

	var r_ps: Dictionary = _add_slider_row(page_sens, "Sensibilidade do Controle (Xbox)", 1.0, 100.0, 50.0, "50")
	sld_pad_sens = r_ps["slider"]
	lbl_pad_sens_val = r_ps["label"]

	chk_invert_y = CheckButton.new()
	_add_row(page_sens, "Inverter Eixo Y", chk_invert_y)

	# --- ABA 4: CONTROLES (PC + XBOX COMPLETO) ---
	page_controls = VBoxContainer.new()
	page_controls.visible = false
	page_controls.add_theme_constant_override("separation", 8)
	content.add_child(page_controls)

	var header_hint := HBoxContainer.new()
	header_hint.add_theme_constant_override("separation", 8)
	page_controls.add_child(header_hint)
	var h_act := Label.new()
	h_act.text = "AÇÃO (CLIQUE PARA REMAPEAR)"
	h_act.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h_act.add_theme_font_size_override("font_size", 12)
	h_act.add_theme_color_override("font_color", TEXT_DIM)
	header_hint.add_child(h_act)

	var h_pc := Label.new()
	h_pc.text = "TECLADO / MOUSE"
	h_pc.custom_minimum_size = Vector2(142, 0)
	h_pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_pc.add_theme_font_size_override("font_size", 12)
	h_pc.add_theme_color_override("font_color", AMBER_TITLE)
	header_hint.add_child(h_pc)

	var h_xb := Label.new()
	h_xb.text = "CONTROLE XBOX"
	h_xb.custom_minimum_size = Vector2(142, 0)
	h_xb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h_xb.add_theme_font_size_override("font_size", 12)
	h_xb.add_theme_color_override("font_color", Color("#6CE58B"))
	header_hint.add_child(h_xb)

	controls_list = VBoxContainer.new()
	controls_list.add_theme_constant_override("separation", 6)
	page_controls.add_child(controls_list)
	_build_controls_rows(sub_f)

	var reset_row := HBoxContainer.new()
	reset_row.alignment = BoxContainer.ALIGNMENT_END
	page_controls.add_child(reset_row)
	btn_reset_controls = Button.new()
	btn_reset_controls.text = "RESTAURAR PADRÕES (PC + XBOX)"
	btn_reset_controls.custom_minimum_size = Vector2(250, 36)
	style_action_button(btn_reset_controls, false)
	reset_row.add_child(btn_reset_controls)


func _build_controls_rows(sub_f: Font) -> void:
	for child: Node in controls_list.get_children():
		child.queue_free()
	_pc_bind_buttons.clear()
	_xbox_bind_buttons.clear()

	var current_cat: String = ""
	for spec: Dictionary in SettingsManager.REMAPPABLE_ACTIONS:
		var cat: String = str(spec.get("category", "GERAL"))
		if cat != current_cat:
			current_cat = cat
			var cat_lbl := Label.new()
			cat_lbl.text = "▸ " + cat
			cat_lbl.add_theme_font_size_override("font_size", 13)
			cat_lbl.add_theme_color_override("font_color", AMBER_HEX)
			if sub_f != null:
				cat_lbl.add_theme_font_override("font", sub_f)
			controls_list.add_child(cat_lbl)

		var act: StringName = spec["action"] as StringName
		var desc: String = str(spec["label"])

		var row_panel := PanelContainer.new()
		row_panel.add_theme_stylebox_override("panel", make_box(ROW_BG, Color(1.0, 1.0, 1.0, 0.11), 1, 2, 12, 6))
		controls_list.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		row_panel.add_child(hbox)

		var lbl := Label.new()
		lbl.text = desc
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(lbl)

		var pc_btn := Button.new()
		pc_btn.custom_minimum_size = Vector2(142, 32)
		pc_btn.add_theme_font_size_override("font_size", 13)
		pc_btn.text = SettingsManager.get_action_binding_text(act)
		style_action_button(pc_btn, false)
		pc_btn.pressed.connect(_start_rebind.bind(act, &"pc"))
		pc_btn.mouse_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_hover", 0.04))
		hbox.add_child(pc_btn)
		_pc_bind_buttons[act] = pc_btn

		var xb_btn := Button.new()
		xb_btn.custom_minimum_size = Vector2(142, 32)
		xb_btn.add_theme_font_size_override("font_size", 13)
		xb_btn.text = SettingsManager.get_xbox_binding_text(act)
		style_xbox_button(xb_btn, false)
		xb_btn.pressed.connect(_start_rebind.bind(act, &"xbox"))
		xb_btn.mouse_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_hover", 0.04))
		hbox.add_child(xb_btn)
		_xbox_bind_buttons[act] = xb_btn


func _connect_signals() -> void:
	close_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		cancel_rebind()
		close_requested.emit()
	)
	tab_graphics_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		select_tab(0)
	)
	tab_audio_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		select_tab(1)
	)
	tab_sens_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		select_tab(2)
	)
	tab_controls_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		select_tab(3)
	)
	for b: Button in [close_btn, tab_graphics_btn, tab_audio_btn, tab_sens_btn, tab_controls_btn, btn_reset_controls]:
		b.mouse_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_hover", 0.04))

	opt_quality.item_selected.connect(func(idx: int) -> void:
		if _syncing_ui:
			return
		AudioManager.play_sfx(&"ui_click", 0.03)
		SettingsManager.set_quality(idx)
	)
	opt_resolution.item_selected.connect(func(idx: int) -> void:
		if _syncing_ui:
			return
		AudioManager.play_sfx(&"ui_click", 0.03)
		SettingsManager.set_resolution(idx)
	)
	opt_window_mode.item_selected.connect(func(idx: int) -> void:
		if _syncing_ui:
			return
		AudioManager.play_sfx(&"ui_click", 0.03)
		SettingsManager.set_window_mode(idx)
	)
	chk_vsync.toggled.connect(func(on: bool) -> void:
		if _syncing_ui:
			return
		AudioManager.play_sfx(&"ui_click", 0.03)
		SettingsManager.set_vsync(on)
	)

	sld_master.value_changed.connect(func(val: float) -> void:
		lbl_master_val.text = "%d%%" % roundi(val)
		if not _syncing_ui:
			SettingsManager.set_master_volume(val / 100.0)
	)
	sld_sfx.value_changed.connect(func(val: float) -> void:
		lbl_sfx_val.text = "%d%%" % roundi(val)
		if not _syncing_ui:
			SettingsManager.set_sfx_volume(val / 100.0)
	)
	sld_music.value_changed.connect(func(val: float) -> void:
		lbl_music_val.text = "%d%%" % roundi(val)
		if not _syncing_ui:
			SettingsManager.set_music_volume(val / 100.0)
	)

	sld_mouse_sens.value_changed.connect(func(val: float) -> void:
		var iv: int = clampi(roundi(val), 1, 100)
		lbl_mouse_sens_val.text = "%d" % iv
		if not _syncing_ui:
			SettingsManager.set_mouse_sensitivity(iv)
	)
	sld_pad_sens.value_changed.connect(func(val: float) -> void:
		var iv: int = clampi(roundi(val), 1, 100)
		lbl_pad_sens_val.text = "%d" % iv
		if not _syncing_ui:
			SettingsManager.set_gamepad_sensitivity(iv)
	)
	chk_invert_y.toggled.connect(func(on: bool) -> void:
		if _syncing_ui:
			return
		AudioManager.play_sfx(&"ui_click", 0.03)
		SettingsManager.set_invert_y(on)
	)

	btn_reset_controls.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		cancel_rebind()
		SettingsManager.reset_controls_to_default()
		refresh_control_labels()
	)

	if SettingsManager != null:
		SettingsManager.controls_changed.connect(refresh_control_labels)


func refresh_all_values() -> void:
	if SettingsManager == null:
		return
	_syncing_ui = true
	opt_quality.select(clampi(SettingsManager.quality_index, 0, opt_quality.item_count - 1))
	opt_resolution.select(clampi(SettingsManager.resolution_index, 0, opt_resolution.item_count - 1))
	opt_window_mode.select(clampi(SettingsManager.window_mode_index, 0, opt_window_mode.item_count - 1))
	chk_vsync.button_pressed = SettingsManager.vsync_enabled

	sld_master.value = roundf(SettingsManager.master_volume * 100.0)
	lbl_master_val.text = "%d%%" % roundi(sld_master.value)
	sld_sfx.value = roundf(SettingsManager.sfx_volume * 100.0)
	lbl_sfx_val.text = "%d%%" % roundi(sld_sfx.value)
	sld_music.value = roundf(SettingsManager.music_volume * 100.0)
	lbl_music_val.text = "%d%%" % roundi(sld_music.value)

	sld_mouse_sens.value = float(SettingsManager.mouse_sensitivity)
	lbl_mouse_sens_val.text = "%d" % SettingsManager.mouse_sensitivity
	sld_pad_sens.value = float(SettingsManager.gamepad_sensitivity)
	lbl_pad_sens_val.text = "%d" % SettingsManager.gamepad_sensitivity
	chk_invert_y.button_pressed = SettingsManager.invert_y
	_syncing_ui = false
	refresh_control_labels()


func refresh_control_labels() -> void:
	for act_var: Variant in _pc_bind_buttons.keys():
		var act: StringName = act_var as StringName
		var bp := _pc_bind_buttons[act] as Button
		if bp != null:
			var cap_pc: bool = (_rebind_action == act and _rebind_mode == &"pc")
			bp.text = "Pressione tecla..." if cap_pc else SettingsManager.get_action_binding_text(act)
			style_action_button(bp, cap_pc)
	for act_var2: Variant in _xbox_bind_buttons.keys():
		var act2: StringName = act_var2 as StringName
		var bx := _xbox_bind_buttons[act2] as Button
		if bx != null:
			var cap_xb: bool = (_rebind_action == act2 and _rebind_mode == &"xbox")
			bx.text = "Botão Xbox..." if cap_xb else SettingsManager.get_xbox_binding_text(act2)
			style_xbox_button(bx, cap_xb)


func select_tab(tab_idx: int) -> void:
	cancel_rebind()
	_active_tab = clampi(tab_idx, 0, 3)
	page_graphics.visible = (_active_tab == 0)
	page_audio.visible = (_active_tab == 1)
	page_sens.visible = (_active_tab == 2)
	page_controls.visible = (_active_tab == 3)

	var tabs: Array[Button] = [tab_graphics_btn, tab_audio_btn, tab_sens_btn, tab_controls_btn]
	for i: int in range(tabs.size()):
		style_tab_button(tabs[i], i == _active_tab)


func is_capturing_rebind() -> bool:
	return _rebind_action != &""


func cancel_rebind() -> void:
	if _rebind_action == &"":
		return
	_rebind_action = &""
	_rebind_mode = &""
	refresh_control_labels()


func _start_rebind(action: StringName, mode: StringName) -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	_rebind_action = action
	_rebind_mode = mode
	refresh_control_labels()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _rebind_action == &"":
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		get_viewport().set_input_as_handled()
		if ke.keycode == KEY_ESCAPE:
			cancel_rebind()
			return
		if _rebind_mode == &"pc":
			SettingsManager.rebind_action(_rebind_action, ke)
			AudioManager.play_sfx(&"ui_click", 0.03)
			_rebind_action = &""
			_rebind_mode = &""
			refresh_control_labels()
	elif event is InputEventMouseButton and _rebind_mode == &"pc":
		var me := event as InputEventMouseButton
		if not me.pressed or me.button_index == MOUSE_BUTTON_WHEEL_UP or me.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			return
		get_viewport().set_input_as_handled()
		SettingsManager.rebind_action(_rebind_action, me)
		AudioManager.play_sfx(&"ui_click", 0.03)
		_rebind_action = &""
		_rebind_mode = &""
		refresh_control_labels()
	elif event is InputEventJoypadButton and _rebind_mode == &"xbox":
		var jb := event as InputEventJoypadButton
		if not jb.pressed:
			return
		get_viewport().set_input_as_handled()
		SettingsManager.rebind_xbox_action(_rebind_action, jb)
		AudioManager.play_sfx(&"ui_click", 0.03)
		_rebind_action = &""
		_rebind_mode = &""
		refresh_control_labels()
	elif event is InputEventJoypadMotion and _rebind_mode == &"xbox":
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) < 0.72:
			return
		get_viewport().set_input_as_handled()
		SettingsManager.rebind_xbox_action(_rebind_action, jm)
		AudioManager.play_sfx(&"ui_click", 0.03)
		_rebind_action = &""
		_rebind_mode = &""
		refresh_control_labels()


func _make_tab_btn(txt: String, f: Font) -> Button:
	var b := Button.new()
	b.text = txt
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 14)
	if f != null:
		b.add_theme_font_override("font", f)
	return b


func _add_row(parent: VBoxContainer, label_text: String, ctrl: Control) -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", make_box(ROW_BG, Color(1.0, 1.0, 1.0, 0.12), 1, 2, 16, 10))
	parent.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	row.add_child(hb)
	var l := Label.new()
	l.text = label_text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(l)
	hb.add_child(ctrl)
	return row


func _add_slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, def_v: float, def_txt: String) -> Dictionary:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", make_box(ROW_BG, Color(1.0, 1.0, 1.0, 0.12), 1, 2, 16, 10))
	parent.add_child(row)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	row.add_child(hb)
	var l := Label.new()
	l.text = label_text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(l)
	var val_l := Label.new()
	val_l.text = def_txt
	val_l.custom_minimum_size = Vector2(46, 0)
	val_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hb.add_child(val_l)
	var sld := HSlider.new()
	sld.min_value = min_v
	sld.max_value = max_v
	sld.step = 1.0
	sld.value = def_v
	sld.custom_minimum_size = Vector2(210, 26)
	sld.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(sld)
	return {"row": row, "slider": sld, "label": val_l}


static func style_tab_button(tb: Button, is_active: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.22, 0.16, 0.06, 0.34) if is_active else Color(0.0, 0.0, 0.0, 0.0)
	sb.border_color = AMBER_HEX if is_active else Color(1.0, 1.0, 1.0, 0.14)
	sb.border_width_bottom = 3 if is_active else 1
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 9
	var sb_hov := sb.duplicate() as StyleBoxFlat
	sb_hov.bg_color = Color(0.22, 0.16, 0.06, 0.26)
	sb_hov.border_color = AMBER_HEX
	tb.add_theme_stylebox_override("normal", sb)
	tb.add_theme_stylebox_override("hover", sb_hov)
	tb.add_theme_stylebox_override("focus", sb_hov)
	tb.add_theme_stylebox_override("pressed", sb)
	tb.add_theme_color_override("font_color", TEXT_WHITE if is_active else TEXT_DIM)
	tb.add_theme_color_override("font_hover_color", AMBER_BRIGHT)
	tb.add_theme_color_override("font_focus_color", AMBER_BRIGHT)


static func style_action_button(btn: Button, capturing: bool = false) -> void:
	var sb_norm := make_box(
		Color(0.25, 0.17, 0.06, 0.92) if capturing else Color(0.06, 0.07, 0.08, 0.88),
		AMBER_BRIGHT if capturing else Color(1.0, 1.0, 1.0, 0.20),
		2 if capturing else 1,
		2,
		10,
		5
	)
	var sb_hov := make_box(Color(0.22, 0.15, 0.06, 0.92), AMBER_HEX, 1, 2, 10, 5)
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("focus", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_hov)
	btn.add_theme_color_override("font_color", AMBER_BRIGHT if capturing else TEXT_WHITE)
	btn.add_theme_color_override("font_hover_color", AMBER_BRIGHT)


static func style_xbox_button(btn: Button, capturing: bool = false) -> void:
	var xbox_green := Color("#5ED87A")
	var sb_norm := make_box(
		Color(0.09, 0.24, 0.13, 0.92) if capturing else Color(0.05, 0.08, 0.06, 0.86),
		xbox_green if capturing else Color(0.37, 0.85, 0.48, 0.34),
		2 if capturing else 1,
		2,
		10,
		5
	)
	var sb_hov := make_box(Color(0.09, 0.22, 0.12, 0.92), xbox_green, 1, 2, 10, 5)
	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hov)
	btn.add_theme_stylebox_override("focus", sb_hov)
	btn.add_theme_stylebox_override("pressed", sb_hov)
	btn.add_theme_color_override("font_color", Color("#A8FFBC") if capturing else Color("#CFF7D8"))
	btn.add_theme_color_override("font_hover_color", Color("#A8FFBC"))


static func make_box(bg: Color, border: Color, bw: int = 1, radius: int = 2, pad_h: int = 14, pad_v: int = 9) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func _make_grabber_texture(fill: Color, border: Color) -> ImageTexture:
	var img := Image.create(12, 22, false, Image.FORMAT_RGBA8)
	for y: int in range(22):
		for x: int in range(12):
			var is_edge: bool = (x == 0 or x == 11 or y == 0 or y == 21)
			img.set_pixel(x, y, border if is_edge else fill)
	return ImageTexture.create_from_image(img)


static func _make_switch_texture(checked: bool) -> ImageTexture:
	var w: int = 50
	var h: int = 24
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var bg := Color(0.24, 0.17, 0.06, 0.95) if checked else Color(0.06, 0.07, 0.08, 0.95)
	var edge := Color("#D99B38") if checked else Color(1.0, 1.0, 1.0, 0.25)
	var knob := Color("#E8B254") if checked else Color(0.62, 0.65, 0.68, 1.0)
	var kx0: int = (w - 22) if checked else 3
	var kx1: int = (w - 4) if checked else 21
	for y: int in range(h):
		for x: int in range(w):
			if x == 0 or x == w - 1 or y == 0 or y == h - 1:
				img.set_pixel(x, y, edge)
			elif x >= kx0 and x <= kx1 and y >= 3 and y <= h - 4:
				img.set_pixel(x, y, knob)
			else:
				img.set_pixel(x, y, bg)
	return ImageTexture.create_from_image(img)
