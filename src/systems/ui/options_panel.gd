class_name OptionsPanel
extends PanelContainer
## Painel de Opções In-Game (aberto pelo Menu de Pausa) usando o novo SettingsContentView
## tático escuro/âmbar (#D99B38) com as 4 abas: GRÁFICOS, ÁUDIO, SENSIBILIDADE e CONTROLES (PC + Xbox).

signal closed

var settings_view: SettingsContentView = null


func _ready() -> void:
	visible = false
	theme = SettingsContentView.build_tactical_settings_theme()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.052, 0.058, 0.064, 0.94)
	sb.border_color = SettingsContentView.AMBER_HEX
	sb.set_border_width_all(1)
	sb.border_width_top = 2
	sb.set_corner_radius_all(2)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	sb.shadow_size = 22
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 22
	sb.content_margin_bottom = 22
	add_theme_stylebox_override("panel", sb)

	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(780, 620)
	offset_left = -390.0
	offset_top = -310.0
	offset_right = 390.0
	offset_bottom = 310.0
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	grow_vertical = Control.GROW_DIRECTION_BOTH

	settings_view = SettingsContentView.new()
	settings_view.close_requested.connect(close_panel)
	add_child(settings_view)


func open_panel(tab_idx: int = 0) -> void:
	if settings_view != null:
		settings_view.refresh_all_values()
		settings_view.select_tab(tab_idx)
	visible = true
	if settings_view != null and settings_view.tab_graphics_btn != null:
		settings_view.tab_graphics_btn.grab_focus()


func close_panel() -> void:
	if settings_view != null:
		settings_view.cancel_rebind()
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if settings_view != null and settings_view.is_capturing_rebind():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_panel()
	elif event is InputEventJoypadButton and event.pressed:
		if (event as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			close_panel()
