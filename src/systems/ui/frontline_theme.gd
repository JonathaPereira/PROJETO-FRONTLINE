class_name FrontlineTheme
extends RefCounted
## Fábrica central de estilo visual sci-fi militar (Theme e StyleBoxFlat) para HUD e Lobby.

const BG_DARK := Color(0.05, 0.07, 0.11, 0.88)
const BG_CARD := Color(0.08, 0.11, 0.16, 0.92)
const BG_SLOT := Color(0.10, 0.14, 0.21, 0.94)
const BORDER_SUBTLE := Color(0.20, 0.29, 0.40, 0.95)
const ACCENT_AMBER := Color(0.95, 0.72, 0.14, 1.0)
const ACCENT_CYAN := Color(0.18, 0.84, 0.98, 1.0)
const ACCENT_GREEN := Color(0.22, 0.85, 0.46, 1.0)
const ACCENT_RED := Color(0.95, 0.26, 0.26, 1.0)
const TEXT_MAIN := Color(0.92, 0.95, 0.98, 1.0)
const TEXT_MUTED := Color(0.62, 0.70, 0.80, 1.0)

const FONT_BODY_PATH := "res://assets/fonts/Barlow-SemiBold.ttf"
const FONT_BODY_BOLD_PATH := "res://assets/fonts/Barlow-Bold.ttf"
const FONT_DISPLAY_PATH := "res://assets/fonts/ChakraPetch-Bold.ttf"
const FONT_SUBHEADER_PATH := "res://assets/fonts/ChakraPetch-SemiBold.ttf"


static func get_body_font() -> Font:
	if ResourceLoader.exists(FONT_BODY_PATH):
		return load(FONT_BODY_PATH) as Font
	return null


static func get_ui_bold_font() -> Font:
	if ResourceLoader.exists(FONT_BODY_BOLD_PATH):
		return load(FONT_BODY_BOLD_PATH) as Font
	return null


static func get_display_font() -> Font:
	if ResourceLoader.exists(FONT_DISPLAY_PATH):
		return load(FONT_DISPLAY_PATH) as Font
	return null


static func get_subheader_font() -> Font:
	if ResourceLoader.exists(FONT_SUBHEADER_PATH):
		return load(FONT_SUBHEADER_PATH) as Font
	return null


static func make_panel_style(
	bg_color: Color = BG_DARK,
	border_color: Color = BORDER_SUBTLE,
	border_px: int = 1,
	radius_px: int = 4,
	pad_h: int = 12,
	pad_v: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_px)
	sb.set_corner_radius_all(radius_px)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_bar_fill(fill_color: Color, radius_px: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_color
	sb.set_corner_radius_all(radius_px)
	return sb


static func make_bar_bg(radius_px: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.09, 0.95)
	sb.border_color = Color(0.16, 0.24, 0.34, 0.9)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius_px)
	return sb


static func build_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 15
	var body_f: Font = get_body_font()
	if body_f != null:
		theme.default_font = body_f
	var disp_f: Font = get_display_font()

	# PanelContainer
	theme.set_stylebox("panel", "PanelContainer", make_panel_style())

	# Label
	theme.set_color("font_color", "Label", TEXT_MAIN)

	# Button
	var btn_norm := make_panel_style(Color(0.11, 0.16, 0.24, 0.95), Color(0.24, 0.38, 0.54, 1.0), 1, 4, 14, 9)
	var btn_hover := make_panel_style(Color(0.16, 0.24, 0.35, 1.0), ACCENT_AMBER, 2, 4, 14, 9)
	var btn_press := make_panel_style(Color(0.22, 0.31, 0.44, 1.0), ACCENT_CYAN, 2, 4, 14, 9)
	var btn_dis := make_panel_style(Color(0.07, 0.09, 0.13, 0.75), Color(0.15, 0.19, 0.25, 0.7), 1, 4, 14, 9)
	theme.set_stylebox("normal", "Button", btn_norm)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("focus", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_press)
	theme.set_stylebox("disabled", "Button", btn_dis)
	theme.set_color("font_color", "Button", TEXT_MAIN)
	theme.set_color("font_hover_color", "Button", ACCENT_AMBER)
	theme.set_color("font_focus_color", "Button", ACCENT_AMBER)
	theme.set_color("font_disabled_color", "Button", Color(0.45, 0.50, 0.58, 0.7))

	# LineEdit
	var le_norm := make_panel_style(Color(0.04, 0.06, 0.10, 0.98), BORDER_SUBTLE, 1, 4, 10, 6)
	var le_focus := make_panel_style(Color(0.06, 0.09, 0.14, 1.0), ACCENT_CYAN, 2, 4, 10, 6)
	theme.set_stylebox("normal", "LineEdit", le_norm)
	theme.set_stylebox("focus", "LineEdit", le_focus)
	theme.set_color("font_color", "LineEdit", TEXT_MAIN)

	# ProgressBar
	theme.set_stylebox("background", "ProgressBar", make_bar_bg())
	theme.set_stylebox("fill", "ProgressBar", make_bar_fill(ACCENT_CYAN))

	# TabContainer
	theme.set_stylebox("panel", "TabContainer", make_panel_style(Color(0.05, 0.08, 0.13, 0.96), BORDER_SUBTLE, 1, 5, 14, 12))
	theme.set_stylebox("tab_selected", "TabContainer", make_panel_style(Color(0.14, 0.21, 0.31, 1.0), ACCENT_AMBER, 2, 4, 16, 7))
	theme.set_stylebox("tab_hovered", "TabContainer", make_panel_style(Color(0.12, 0.18, 0.27, 0.95), ACCENT_CYAN, 1, 4, 16, 7))
	theme.set_stylebox("tab_unselected", "TabContainer", make_panel_style(Color(0.07, 0.10, 0.15, 0.90), BORDER_SUBTLE, 1, 4, 16, 7))
	theme.set_color("font_selected_color", "TabContainer", ACCENT_AMBER)
	theme.set_color("font_hovered_color", "TabContainer", ACCENT_CYAN)
	theme.set_color("font_unselected_color", "TabContainer", TEXT_MUTED)
	if disp_f != null:
		theme.set_font("font", "TabContainer", disp_f)

	return theme
