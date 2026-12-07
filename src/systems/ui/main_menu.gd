class_name MainMenu
extends Control
## Tela Inicial Unificada do Projeto Frontline (substitui integralmente o Lobby antigo na tela).
## Painel lateral esquerdo fixo (COOPERATIVO, MULTIPLAYER, CONFIGURAÇÕES, SAIR) + painel direito
## unificado em vidro escuro translúcido e destaque âmbar (#D99B38) sobre fundo 3D Floresta/Bunker com DoF.

signal solo_match_requested(player_name: String, map_id: StringName)
signal story_mission_requested(player_name: String, mission_index: int)
signal start_match_requested(map_id: StringName)
signal cooperative_requested
signal multiplayer_requested
signal quit_requested

const AMBER_HEX := Color("#D99B38")
const AMBER_BRIGHT := Color("#F4C46A")
const AMBER_TITLE := Color("#D6BE8E")
const PANEL_BG := Color(0.048, 0.055, 0.062, 0.85)
const ROW_BG := Color(0.075, 0.084, 0.094, 0.74)
const BORDER_SUBTLE := Color(1.0, 1.0, 1.0, 0.16)
const TEXT_WHITE := Color(0.95, 0.96, 0.97, 1.0)
const TEXT_DIM := Color(0.68, 0.72, 0.75, 1.0)

const BACKDROP_3D_SCENE: PackedScene = preload("res://src/maps/main_menu_backdrop_3d.tscn")
const LOGO_TEXTURE_PATH := "res://assets/ui/frontline_logo.png"

const MAP_LABELS: Array[String] = [
	"Posto Avançado Alfa (Deserto)",
	"Estação Oceânica (Aquático)",
	"Fortaleza do Cânion (Montanha • 1º Andar)",
	"Caldeira Vulcânica (Solo de Lava)",
	"Complexo Subterrâneo — Bunker / Laboratório",
	"Laboratório Anelar",
	"Expedição — Setor Íris",
	"Bosque do Bunker",
]

@export var embed_backdrop_3d: bool = true

@onready var viewport_container: SubViewportContainer = $BackdropViewportContainer
@onready var sub_viewport: SubViewport = $BackdropViewportContainer/SubViewport
@onready var left_sidebar: PanelContainer = $LeftSidebar
@onready var logo_rect: TextureRect = $LeftSidebar/SidebarVBox/HeaderBox/LogoRect
@onready var title_top_lbl: Label = $LeftSidebar/SidebarVBox/HeaderBox/TitleTopLabel
@onready var title_main_lbl: Label = $LeftSidebar/SidebarVBox/HeaderBox/TitleMainLabel
@onready var btn_coop: Button = $LeftSidebar/SidebarVBox/ButtonsVBox/CoopButton
@onready var btn_multi: Button = $LeftSidebar/SidebarVBox/ButtonsVBox/MultiButton
@onready var btn_settings: Button = $LeftSidebar/SidebarVBox/ButtonsVBox/SettingsButton
@onready var btn_quit: Button = $LeftSidebar/SidebarVBox/ButtonsVBox/QuitButton
@onready var rank_footer_lbl: Label = $LeftSidebar/SidebarVBox/FooterBox/RankLabel

@onready var right_panel: PanelContainer = $RightPanel
@onready var right_root: VBoxContainer = $RightPanel/RightRoot

# Alias para compatibilidade direta com testes e integrações externas
var settings_panel: PanelContainer:
	get:
		return right_panel

var settings_view: SettingsContentView = null
var page_graphics: VBoxContainer:
	get:
		return settings_view.page_graphics if settings_view != null else null
var page_audio: VBoxContainer:
	get:
		return settings_view.page_audio if settings_view != null else null
var page_sens: VBoxContainer:
	get:
		return settings_view.page_sens if settings_view != null else null
var page_controls: VBoxContainer:
	get:
		return settings_view.page_controls if settings_view != null else null
var controls_list: VBoxContainer:
	get:
		return settings_view.controls_list if settings_view != null else null

# Subpainéis unificados do painel direito (&"", &"coop", &"multi", &"settings")
var _active_section: StringName = &""
var _coop_view: VBoxContainer = null
var _multi_view: VBoxContainer = null

# Controles de Cooperativo / Solo / História
var _coop_tab_quick_btn: Button = null
var _coop_tab_story_btn: Button = null
var _coop_quick_box: VBoxContainer = null
var _coop_story_box: VBoxContainer = null
var _coop_name_edit: LineEdit = null
var _coop_map_select: OptionButton = null
var _coop_progression_chk: CheckButton = null
var _coop_weapon_select: OptionButton = null
var _coop_career_lbl: Label = null
var _coop_start_btn: Button = null

# Controles de Multiplayer LAN / Online
var _multi_name_edit: LineEdit = null
var _multi_map_select: OptionButton = null
var _multi_ip_edit: LineEdit = null
var _multi_port_edit: LineEdit = null
var _multi_host_btn: Button = null
var _multi_join_btn: Button = null
var _multi_start_btn: Button = null
var _multi_disconnect_btn: Button = null
var _multi_status_lbl: Label = null
var _multi_peers_lbl: Label = null

var _backdrop_instance: MainMenuBackdrop3D = null
var _panel_tween: Tween = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = SettingsContentView.build_tactical_settings_theme()
	_apply_chrome_styles()
	_setup_backdrop_3d()
	_build_right_views()
	_connect_signals()
	_refresh_profile_and_story()
	_refresh_multi_buttons(false)
	close_right_panel()

	if not DisplayServer.get_name().to_lower().contains("headless"):
		_play_entrance_anim()
		btn_coop.grab_focus()


func _setup_backdrop_3d() -> void:
	if viewport_container == null or sub_viewport == null:
		return
	if not embed_backdrop_3d or DisplayServer.get_name().to_lower().contains("headless"):
		viewport_container.visible = false
		return
	viewport_container.visible = true
	sub_viewport.own_world_3d = true
	sub_viewport.msaa_3d = Viewport.MSAA_4X
	_backdrop_instance = BACKDROP_3D_SCENE.instantiate() as MainMenuBackdrop3D
	sub_viewport.add_child(_backdrop_instance)


func _apply_chrome_styles() -> void:
	var disp_f: Font = FrontlineTheme.get_display_font()
	var sub_f: Font = FrontlineTheme.get_subheader_font()

	var sidebar_sb := StyleBoxFlat.new()
	sidebar_sb.bg_color = PANEL_BG
	sidebar_sb.border_color = BORDER_SUBTLE
	sidebar_sb.border_width_left = 1
	sidebar_sb.border_width_right = 1
	sidebar_sb.content_margin_left = 26
	sidebar_sb.content_margin_right = 26
	sidebar_sb.content_margin_top = 38
	sidebar_sb.content_margin_bottom = 26
	left_sidebar.add_theme_stylebox_override("panel", sidebar_sb)

	var right_sb := StyleBoxFlat.new()
	right_sb.bg_color = Color(0.052, 0.058, 0.064, 0.82)
	right_sb.border_color = Color(1.0, 1.0, 1.0, 0.18)
	right_sb.set_border_width_all(1)
	right_sb.border_width_top = 2
	right_sb.set_corner_radius_all(2)
	right_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.50)
	right_sb.shadow_size = 18
	right_sb.content_margin_left = 28
	right_sb.content_margin_right = 28
	right_sb.content_margin_top = 22
	right_sb.content_margin_bottom = 22
	right_panel.add_theme_stylebox_override("panel", right_sb)

	if logo_rect != null and ResourceLoader.exists(LOGO_TEXTURE_PATH):
		logo_rect.texture = load(LOGO_TEXTURE_PATH) as Texture2D
	if disp_f != null:
		title_top_lbl.add_theme_font_override("font", disp_f)
		title_main_lbl.add_theme_font_override("font", disp_f)
	if sub_f != null:
		for mb: Button in [btn_coop, btn_multi, btn_settings, btn_quit]:
			mb.add_theme_font_override("font", sub_f)

	title_top_lbl.add_theme_color_override("font_color", Color(0.88, 0.90, 0.92, 0.95))
	title_main_lbl.add_theme_color_override("font_color", Color(0.96, 0.96, 0.96, 1.0))
	title_main_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.72))
	title_main_lbl.add_theme_constant_override("shadow_offset_y", 3)
	rank_footer_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.80, 0.68))

	for b: Button in [btn_coop, btn_multi, btn_settings, btn_quit]:
		_style_menu_button(b, false)


func _build_right_views() -> void:
	for child: Node in right_root.get_children():
		child.queue_free()

	_coop_view = _build_coop_view()
	_coop_view.visible = false
	right_root.add_child(_coop_view)

	_multi_view = _build_multi_view()
	_multi_view.visible = false
	right_root.add_child(_multi_view)

	settings_view = SettingsContentView.new()
	settings_view.visible = false
	settings_view.close_requested.connect(close_right_panel)
	right_root.add_child(settings_view)


func _build_coop_view() -> VBoxContainer:
	var disp_f: Font = FrontlineTheme.get_display_font()
	var sub_f: Font = FrontlineTheme.get_subheader_font()

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 14)

	# Cabeçalho
	var top := HBoxContainer.new()
	root.add_child(top)
	var ttl := Label.new()
	ttl.text = "COOPERATIVO  //  OPERAÇÃO SOLO"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 28)
	ttl.add_theme_color_override("font_color", AMBER_TITLE)
	if disp_f != null:
		ttl.add_theme_font_override("font", disp_f)
	top.add_child(ttl)

	var xbtn := Button.new()
	xbtn.text = "✕"
	xbtn.custom_minimum_size = Vector2(38, 34)
	SettingsContentView.style_action_button(xbtn, false)
	xbtn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		close_right_panel()
	)
	top.add_child(xbtn)

	# Abas internas: Operação Rápida vs Modo História
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	root.add_child(tabs)

	_coop_tab_quick_btn = Button.new()
	_coop_tab_quick_btn.text = "OPERAÇÃO RÁPIDA / EXPEDIÇÃO"
	_coop_tab_quick_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coop_tab_quick_btn.add_theme_font_size_override("font_size", 14)
	if sub_f != null:
		_coop_tab_quick_btn.add_theme_font_override("font", sub_f)
	_coop_tab_quick_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		_select_coop_subtab(0)
	)
	tabs.add_child(_coop_tab_quick_btn)

	_coop_tab_story_btn = Button.new()
	_coop_tab_story_btn.text = "CAMPANHA (MODO HISTÓRIA)"
	_coop_tab_story_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coop_tab_story_btn.add_theme_font_size_override("font_size", 14)
	if sub_f != null:
		_coop_tab_story_btn.add_theme_font_override("font", sub_f)
	_coop_tab_story_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		_select_coop_subtab(1)
	)
	tabs.add_child(_coop_tab_story_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 10)
	scroll.add_child(content)

	# --- Sub-aba 0: Operação Rápida ---
	_coop_quick_box = VBoxContainer.new()
	_coop_quick_box.add_theme_constant_override("separation", 10)
	content.add_child(_coop_quick_box)

	_coop_name_edit = LineEdit.new()
	_coop_name_edit.custom_minimum_size = Vector2(260, 36)
	_coop_name_edit.placeholder_text = "Nome do Operador"
	_coop_name_edit.text = SaveManager.get_player_name() if SaveManager != null else "Soldado"
	_add_tactical_row(_coop_quick_box, "Nome do Operador", _coop_name_edit)

	_coop_map_select = OptionButton.new()
	_coop_map_select.custom_minimum_size = Vector2(310, 38)
	for ml: String in MAP_LABELS:
		_coop_map_select.add_item(ml)
	# Destaca Expedição — Setor Íris como mapa inicial sugerido ou Posto Alfa (0)
	_coop_map_select.select(0)
	_add_tactical_row(_coop_quick_box, "Setor / Mapa de Operação", _coop_map_select)

	_coop_progression_chk = CheckButton.new()
	_coop_progression_chk.button_pressed = SaveManager.is_arsenal_progression_enabled() if SaveManager != null else true
	_coop_progression_chk.toggled.connect(func(on: bool) -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		if SaveManager != null:
			SaveManager.set_setting("arsenal_progression_mode", on)
		if _coop_weapon_select != null:
			_coop_weapon_select.disabled = on
	)
	_add_tactical_row(_coop_quick_box, "Progressão Roguelike (Pistola M9-X → Arma Elemental)", _coop_progression_chk)

	_coop_weapon_select = OptionButton.new()
	_coop_weapon_select.custom_minimum_size = Vector2(260, 36)
	for wn: String in LobbyUI.LOADOUT_NAMES:
		_coop_weapon_select.add_item(wn)
	if SaveManager != null:
		_coop_weapon_select.select(SaveManager.get_primary_weapon_index())
		_coop_weapon_select.disabled = SaveManager.is_arsenal_progression_enabled()
	_coop_weapon_select.item_selected.connect(func(idx: int) -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		if SaveManager != null:
			SaveManager.set_setting("primary_weapon_index", idx)
	)
	_add_tactical_row(_coop_quick_box, "Arma Inicial (Modo Clássico)", _coop_weapon_select)

	var career_card := PanelContainer.new()
	career_card.add_theme_stylebox_override("panel", SettingsContentView.make_box(Color(0.06, 0.07, 0.08, 0.80), Color(AMBER_HEX.r, AMBER_HEX.g, AMBER_HEX.b, 0.35), 1, 2, 16, 12))
	_coop_quick_box.add_child(career_card)
	_coop_career_lbl = Label.new()
	_coop_career_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_coop_career_lbl.add_theme_font_size_override("font_size", 14)
	_coop_career_lbl.add_theme_color_override("font_color", TEXT_DIM)
	career_card.add_child(_coop_career_lbl)

	_coop_start_btn = Button.new()
	_coop_start_btn.text = "INICIAR OPERAÇÃO"
	_coop_start_btn.custom_minimum_size = Vector2(0, 54)
	_coop_start_btn.add_theme_font_size_override("font_size", 20)
	if disp_f != null:
		_coop_start_btn.add_theme_font_override("font", disp_f)
	_style_primary_amber_button(_coop_start_btn)
	_coop_start_btn.pressed.connect(_on_coop_start_pressed)
	_coop_start_btn.mouse_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_hover", 0.04))
	_coop_quick_box.add_child(_coop_start_btn)

	# --- Sub-aba 1: Modo História ---
	_coop_story_box = VBoxContainer.new()
	_coop_story_box.visible = false
	_coop_story_box.add_theme_constant_override("separation", 10)
	content.add_child(_coop_story_box)

	_select_coop_subtab(0)
	return root


func _build_multi_view() -> VBoxContainer:
	var disp_f: Font = FrontlineTheme.get_display_font()

	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 12)

	var top := HBoxContainer.new()
	root.add_child(top)
	var ttl := Label.new()
	ttl.text = "MULTIPLAYER  //  ESQUADRÃO 1–4"
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ttl.add_theme_font_size_override("font_size", 28)
	ttl.add_theme_color_override("font_color", AMBER_TITLE)
	if disp_f != null:
		ttl.add_theme_font_override("font", disp_f)
	top.add_child(ttl)

	var xbtn := Button.new()
	xbtn.text = "✕"
	xbtn.custom_minimum_size = Vector2(38, 34)
	SettingsContentView.style_action_button(xbtn, false)
	xbtn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		close_right_panel()
	)
	top.add_child(xbtn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	scroll.add_child(box)

	_multi_name_edit = LineEdit.new()
	_multi_name_edit.custom_minimum_size = Vector2(260, 36)
	_multi_name_edit.text = SaveManager.get_player_name() if SaveManager != null else "Soldado"
	_add_tactical_row(box, "Nome do Operador", _multi_name_edit)

	_multi_map_select = OptionButton.new()
	_multi_map_select.custom_minimum_size = Vector2(310, 38)
	for ml: String in MAP_LABELS:
		_multi_map_select.add_item(ml)
	_multi_map_select.select(LobbyUI.MAP_IDS.find(ExpeditionLaboratory.MAP_ID))
	_add_tactical_row(box, "Setor da Sala (Host)", _multi_map_select)

	var addr_row := HBoxContainer.new()
	addr_row.add_theme_constant_override("separation", 8)
	_multi_ip_edit = LineEdit.new()
	_multi_ip_edit.text = "127.0.0.1"
	_multi_ip_edit.custom_minimum_size = Vector2(180, 36)
	_multi_port_edit = LineEdit.new()
	_multi_port_edit.text = "7777"
	_multi_port_edit.custom_minimum_size = Vector2(80, 36)
	addr_row.add_child(_multi_ip_edit)
	addr_row.add_child(_multi_port_edit)
	_add_tactical_row(box, "Endereço IP / Porta", addr_row)

	var net_btns := HBoxContainer.new()
	net_btns.add_theme_constant_override("separation", 10)
	box.add_child(net_btns)

	_multi_host_btn = Button.new()
	_multi_host_btn.text = "CRIAR SALA (HOST)"
	_multi_host_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_multi_host_btn.custom_minimum_size = Vector2(0, 46)
	_style_primary_amber_button(_multi_host_btn)
	_multi_host_btn.pressed.connect(_on_multi_host_pressed)
	net_btns.add_child(_multi_host_btn)

	_multi_join_btn = Button.new()
	_multi_join_btn.text = "ENTRAR NA SALA"
	_multi_join_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_multi_join_btn.custom_minimum_size = Vector2(0, 46)
	SettingsContentView.style_action_button(_multi_join_btn, false)
	_multi_join_btn.pressed.connect(_on_multi_join_pressed)
	net_btns.add_child(_multi_join_btn)

	# Card de Esquadrão / Status / Ping / IPs LAN
	var squad_card := PanelContainer.new()
	squad_card.add_theme_stylebox_override("panel", SettingsContentView.make_box(Color(0.06, 0.07, 0.08, 0.84), BORDER_SUBTLE, 1, 2, 16, 12))
	box.add_child(squad_card)
	var sq_v := VBoxContainer.new()
	sq_v.add_theme_constant_override("separation", 6)
	squad_card.add_child(sq_v)

	_multi_status_lbl = Label.new()
	_multi_status_lbl.text = "Pronto para hospedar ou conectar em rede local/online."
	_multi_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_multi_status_lbl.add_theme_color_override("font_color", AMBER_BRIGHT)
	sq_v.add_child(_multi_status_lbl)

	_multi_peers_lbl = Label.new()
	_multi_peers_lbl.text = "Esquadrão: nenhum jogador conectado."
	_multi_peers_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_multi_peers_lbl.add_theme_color_override("font_color", TEXT_DIM)
	sq_v.add_child(_multi_peers_lbl)

	var host_act_row := HBoxContainer.new()
	host_act_row.add_theme_constant_override("separation", 10)
	box.add_child(host_act_row)

	_multi_start_btn = Button.new()
	_multi_start_btn.text = "INICIAR PARTIDA"
	_multi_start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_multi_start_btn.custom_minimum_size = Vector2(0, 48)
	if disp_f != null:
		_multi_start_btn.add_theme_font_override("font", disp_f)
	_style_primary_amber_button(_multi_start_btn)
	_multi_start_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		start_match_requested.emit(get_selected_multi_map_id())
	)
	host_act_row.add_child(_multi_start_btn)

	_multi_disconnect_btn = Button.new()
	_multi_disconnect_btn.text = "DESCONECTAR"
	_multi_disconnect_btn.custom_minimum_size = Vector2(160, 48)
	SettingsContentView.style_action_button(_multi_disconnect_btn, false)
	_multi_disconnect_btn.pressed.connect(_on_multi_disconnect_pressed)
	host_act_row.add_child(_multi_disconnect_btn)

	return root


func _connect_signals() -> void:
	btn_coop.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		cooperative_requested.emit()
		toggle_section(&"coop")
	)
	btn_multi.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		multiplayer_requested.emit()
		toggle_section(&"multi")
	)
	btn_settings.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		toggle_section(&"settings")
	)
	btn_quit.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		quit_requested.emit()
		if quit_requested.get_connections().is_empty():
			get_tree().quit(0)
	)
	for b: Button in [btn_coop, btn_multi, btn_settings, btn_quit]:
		b.mouse_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_hover", 0.04))

	if SaveManager != null:
		SaveManager.profile_updated.connect(_refresh_profile_and_story)
	if NetworkManager != null:
		NetworkManager.lobby_peers_updated.connect(_on_lobby_peers_updated)
		NetworkManager.peer_pings_updated.connect(func(_p: Dictionary) -> void: _on_lobby_peers_updated(NetworkManager.connected_peers))
		NetworkManager.connection_succeeded.connect(_on_connection_succeeded)
		NetworkManager.connection_failed.connect(_on_connection_failed)
		NetworkManager.server_disconnected.connect(_on_server_disconnected)


func toggle_section(section: StringName) -> void:
	if _active_section == section and right_panel.visible:
		close_right_panel()
	else:
		open_section(section)


func open_section(section: StringName) -> void:
	if settings_view != null:
		settings_view.cancel_rebind()
	_active_section = section
	right_panel.visible = (section != &"")
	_coop_view.visible = (section == &"coop")
	_multi_view.visible = (section == &"multi")
	settings_view.visible = (section == &"settings")

	if section == &"settings" and settings_view != null:
		settings_view.refresh_all_values()
	elif section == &"coop":
		_refresh_profile_and_story()
	elif section == &"multi":
		_on_lobby_peers_updated(NetworkManager.connected_peers)

	_update_sidebar_active_state()
	if right_panel.visible and not DisplayServer.get_name().to_lower().contains("headless"):
		if _panel_tween != null and _panel_tween.is_valid():
			_panel_tween.kill()
		right_panel.modulate.a = 0.0
		_panel_tween = create_tween()
		_panel_tween.tween_property(right_panel, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_SINE)


func close_right_panel() -> void:
	if settings_view != null:
		settings_view.cancel_rebind()
	_active_section = &""
	right_panel.visible = false
	_coop_view.visible = false
	_multi_view.visible = false
	if settings_view != null:
		settings_view.visible = false
	_update_sidebar_active_state()


func toggle_settings() -> void:
	toggle_section(&"settings")


func open_settings(tab_idx: int = -1) -> void:
	open_section(&"settings")
	if tab_idx >= 0 and settings_view != null:
		settings_view.select_tab(tab_idx)


func close_settings() -> void:
	close_right_panel()
	if btn_settings != null and is_inside_tree():
		btn_settings.grab_focus()


func select_settings_tab(tab_idx: int) -> void:
	if settings_view != null:
		settings_view.select_tab(tab_idx)


func get_selected_coop_map_id() -> StringName:
	var idx: int = clampi(_coop_map_select.selected, 0, LobbyUI.MAP_IDS.size() - 1) if _coop_map_select != null else 0
	return LobbyUI.MAP_IDS[idx]


func get_selected_multi_map_id() -> StringName:
	var idx: int = clampi(_multi_map_select.selected, 0, LobbyUI.MAP_IDS.size() - 1) if _multi_map_select != null else 0
	return LobbyUI.MAP_IDS[idx]


func _select_coop_subtab(idx: int) -> void:
	_coop_quick_box.visible = (idx == 0)
	_coop_story_box.visible = (idx == 1)
	SettingsContentView.style_tab_button(_coop_tab_quick_btn, idx == 0)
	SettingsContentView.style_tab_button(_coop_tab_story_btn, idx == 1)


func _update_sidebar_active_state() -> void:
	_style_menu_button(btn_coop, _active_section == &"coop")
	_style_menu_button(btn_multi, _active_section == &"multi")
	_style_menu_button(btn_settings, _active_section == &"settings")
	_style_menu_button(btn_quit, false)


func _refresh_profile_and_story() -> void:
	if SaveManager == null:
		return
	var career: Dictionary = SaveManager.get_career()
	var rk: int = int(career.get("commander_rank", 1))
	var pname: String = SaveManager.get_player_name()
	if rank_footer_lbl != null:
		rank_footer_lbl.text = "%s  •  PATENTE %02d (%s)" % [pname.to_upper(), rk, SaveManager.get_rank_title(rk).to_upper()]
	if _coop_career_lbl != null:
		_coop_career_lbl.text = "CARREIRA: Patente %d (%s)  •  Vitórias: %d / %d  •  Abates: %d  •  Recorde: %d pts" % [
			rk,
			SaveManager.get_rank_title(rk),
			int(career.get("victories", 0)),
			int(career.get("matches_played", 0)),
			int(career.get("total_kills", 0)),
			int(career.get("best_score", 0)),
		]
	_rebuild_story_cards()


func _rebuild_story_cards() -> void:
	if _coop_story_box == null or SaveManager == null:
		return
	for child: Node in _coop_story_box.get_children():
		child.queue_free()

	var unlocked_idx: int = SaveManager.get_unlocked_story_mission()
	for m: Dictionary in StoryMissionCatalog.get_missions():
		var idx: int = int(m["index"])
		var unlocked: bool = idx <= unlocked_idx
		var completed: bool = SaveManager.is_story_mission_completed(idx)

		var card := PanelContainer.new()
		var border_c: Color = Color("#5ED87A") if completed else (AMBER_HEX if unlocked else Color(1.0, 1.0, 1.0, 0.14))
		card.add_theme_stylebox_override("panel", SettingsContentView.make_box(ROW_BG, border_c, 1, 2, 16, 12))
		_coop_story_box.add_child(card)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		card.add_child(hb)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 4)
		hb.add_child(info)

		var st_tag: String = "CONCLUÍDA" if completed else ("DISPONÍVEL" if unlocked else "BLOQUEADA")
		var t_lbl := Label.new()
		t_lbl.text = "%s  [%s]" % [str(m["title"]), st_tag]
		t_lbl.add_theme_color_override("font_color", Color("#7CF096") if completed else (AMBER_BRIGHT if unlocked else TEXT_DIM))
		info.add_child(t_lbl)

		var b_lbl := Label.new()
		b_lbl.text = str(m["briefing"])
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b_lbl.add_theme_font_size_override("font_size", 13)
		b_lbl.add_theme_color_override("font_color", TEXT_DIM)
		info.add_child(b_lbl)

		var play_b := Button.new()
		play_b.text = "INICIAR" if unlocked else "BLOQUEADA"
		play_b.disabled = not unlocked
		play_b.custom_minimum_size = Vector2(126, 40)
		if unlocked:
			_style_primary_amber_button(play_b)
		else:
			SettingsContentView.style_action_button(play_b, false)
		play_b.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"ui_click", 0.03)
			var pname: String = _get_operator_name(_coop_name_edit)
			story_mission_requested.emit(pname, idx)
		)
		hb.add_child(play_b)


func _on_coop_start_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	var pname: String = _get_operator_name(_coop_name_edit)
	if SaveManager != null:
		SaveManager.set_setting("player_name", pname)
	solo_match_requested.emit(pname, get_selected_coop_map_id())


func _on_multi_host_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	var pname: String = _get_operator_name(_multi_name_edit)
	var port: int = clampi(int(_multi_port_edit.text), 1024, 65535)
	if SaveManager != null:
		SaveManager.set_setting("player_name", pname)
	var err: Error = NetworkManager.host_game(port, NetworkManager.MAX_PLAYERS, pname)
	if err == OK:
		var ips: PackedStringArray = NetworkManager.get_local_lan_ips()
		var ip_txt: String = ", ".join(ips) if not ips.is_empty() else "127.0.0.1"
		_multi_status_lbl.text = "Sala criada na porta %d  •  IPs LAN: %s" % [port, ip_txt]
		_refresh_multi_buttons(true)
	else:
		_multi_status_lbl.text = "Falha ao criar sala (código %d)." % int(err)


func _on_multi_join_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	var pname: String = _get_operator_name(_multi_name_edit)
	var ip: String = _multi_ip_edit.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	var port: int = clampi(int(_multi_port_edit.text), 1024, 65535)
	if SaveManager != null:
		SaveManager.set_setting("player_name", pname)
	var err: Error = NetworkManager.join_game(ip, port, pname)
	if err == OK:
		_multi_status_lbl.text = "Conectando em %s:%d..." % [ip, port]
		_refresh_multi_buttons(true)
	else:
		_multi_status_lbl.text = "Falha ao conectar em %s:%d." % [ip, port]


func _on_multi_disconnect_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	NetworkManager.disconnect_game()
	_multi_status_lbl.text = "Desconectado da sala."
	_refresh_multi_buttons(false)


func _on_connection_succeeded() -> void:
	_multi_status_lbl.text = "Conectado à sala! Aguardando o Host iniciar a operação."
	_refresh_multi_buttons(true)


func _on_connection_failed() -> void:
	_multi_status_lbl.text = "Não foi possível conectar ao servidor."
	_refresh_multi_buttons(false)


func _on_server_disconnected() -> void:
	_multi_status_lbl.text = "Conexão encerrada pelo servidor."
	_refresh_multi_buttons(false)


func _on_lobby_peers_updated(peers: Dictionary) -> void:
	if _multi_peers_lbl == null:
		return
	if peers.is_empty():
		_multi_peers_lbl.text = "Esquadrão: nenhum jogador conectado."
		return
	var lines: PackedStringArray = []
	for pid: int in peers.keys():
		var info: Dictionary = peers[pid] as Dictionary
		var pname: String = str(info.get("name", "Soldado"))
		var role: String = "HOST" if pid == 1 else "OPERADOR"
		var ping_ms: int = NetworkManager.get_peer_ping_ms(pid)
		var ping_s: String = "%d ms" % ping_ms if ping_ms >= 0 else "LAN"
		lines.append("• %s [%s] — %s" % [pname, role, ping_s])
	_multi_peers_lbl.text = "ESQUADRÃO (%d / 4):\n%s" % [peers.size(), "\n".join(lines)]


func _refresh_multi_buttons(in_session: bool) -> void:
	if _multi_host_btn == null:
		return
	_multi_host_btn.disabled = in_session
	_multi_join_btn.disabled = in_session
	_multi_disconnect_btn.disabled = not in_session
	_multi_start_btn.disabled = not (in_session and NetworkManager.is_host())


func _get_operator_name(edit: LineEdit) -> String:
	var n: String = edit.text.strip_edges() if edit != null else ""
	return n if not n.is_empty() else "Soldado"


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if settings_view != null and settings_view.is_capturing_rebind():
		return
	if right_panel.visible and event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo and ke.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close_right_panel()


func _play_entrance_anim() -> void:
	left_sidebar.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(left_sidebar, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_SINE)


func _add_tactical_row(parent: VBoxContainer, label_text: String, ctrl: Control) -> PanelContainer:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", SettingsContentView.make_box(ROW_BG, Color(1.0, 1.0, 1.0, 0.12), 1, 2, 16, 10))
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


func _style_menu_button(btn: Button, selected: bool) -> void:
	var norm_bg := Color(0.22, 0.15, 0.06, 0.88) if selected else Color(0.08, 0.09, 0.10, 0.74)
	var norm_border := AMBER_HEX if selected else Color(1.0, 1.0, 1.0, 0.18)
	var norm_bw: int = 2 if selected else 1

	var sb_norm := SettingsContentView.make_box(norm_bg, norm_border, norm_bw, 2, 18, 12)
	if selected:
		sb_norm.shadow_color = Color(AMBER_HEX.r, AMBER_HEX.g, AMBER_HEX.b, 0.30)
		sb_norm.shadow_size = 8

	var sb_hover := SettingsContentView.make_box(Color(0.24, 0.16, 0.06, 0.90), AMBER_HEX, 2, 2, 18, 12)
	sb_hover.shadow_color = Color(AMBER_HEX.r, AMBER_HEX.g, AMBER_HEX.b, 0.36)
	sb_hover.shadow_size = 10

	var sb_press := SettingsContentView.make_box(Color(0.30, 0.21, 0.08, 0.95), AMBER_BRIGHT, 2, 2, 18, 12)

	btn.add_theme_stylebox_override("normal", sb_norm)
	btn.add_theme_stylebox_override("hover", sb_hover)
	btn.add_theme_stylebox_override("focus", sb_hover)
	btn.add_theme_stylebox_override("pressed", sb_press)
	btn.add_theme_color_override("font_color", AMBER_BRIGHT if selected else TEXT_WHITE)
	btn.add_theme_color_override("font_hover_color", AMBER_BRIGHT)
	btn.add_theme_color_override("font_focus_color", AMBER_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)


func _style_primary_amber_button(btn: Button) -> void:
	var sb_n := SettingsContentView.make_box(Color(0.26, 0.18, 0.06, 0.92), AMBER_HEX, 2, 2, 18, 10)
	var sb_h := SettingsContentView.make_box(Color(0.36, 0.25, 0.08, 0.98), AMBER_BRIGHT, 2, 2, 18, 10)
	var sb_d := SettingsContentView.make_box(Color(0.08, 0.09, 0.10, 0.55), Color(1.0, 1.0, 1.0, 0.12), 1, 2, 18, 10)
	btn.add_theme_stylebox_override("normal", sb_n)
	btn.add_theme_stylebox_override("hover", sb_h)
	btn.add_theme_stylebox_override("focus", sb_h)
	btn.add_theme_stylebox_override("pressed", sb_h)
	btn.add_theme_stylebox_override("disabled", sb_d)
	btn.add_theme_color_override("font_color", AMBER_BRIGHT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.5, 0.52, 0.54, 0.6))
