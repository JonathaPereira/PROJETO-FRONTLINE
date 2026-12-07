class_name LobbyUI
extends Control
## Menu Principal animado sobre fundo 3D vivo, com Logo oficial, Modo História, Defesa Solo,
## Multiplayer e Menu de Opções completo (Etapa 10).

signal start_match_requested(map_id: StringName)
signal solo_match_requested(player_name: String, map_id: StringName)
signal story_mission_requested(player_name: String, mission_index: int)
signal back_to_menu_requested

const MAP_IDS: Array[StringName] = [
	&"outpost_alpha",
	&"coastal_rig",
	&"canyon_depot",
	&"lava_caldera",
	&"subterranean_bunker",
	CircularLaboratoryBuilder.MAP_ID,
	ExpeditionLaboratory.MAP_ID,
	BunkerWoods.MAP_ID,
]
const LOADOUT_NAMES: Array[String] = [
	"Fuzil de Assalto M41",
	"Rifle de Plasma MK-II",
	"Lança-Granadas M79",
	"Rifle Sniper Anti-Material",
]
const LOADOUT_TAGS: Array[String] = ["ASSALTO", "PLASMA", "GRANADAS", "SNIPER"]

@onready var main_panel: PanelContainer = $Center/Panel
@onready var squad_card: PanelContainer = $Center/Panel/VBox/SquadCard
@onready var logo_rect: TextureRect = $Center/Panel/VBox/HeaderBar/LogoRect
@onready var title_label: Label = $Center/Panel/VBox/HeaderBar/Titles/TitleLabel
@onready var sub_label: Label = $Center/Panel/VBox/HeaderBar/Titles/SubLabel

@onready var tab_play_btn: Button = $Center/Panel/VBox/NavRow/TabPlayButton
@onready var tab_story_btn: Button = $Center/Panel/VBox/NavRow/TabStoryButton
@onready var tab_multi_btn: Button = $Center/Panel/VBox/NavRow/TabMultiButton

@onready var name_row: HBoxContainer = $Center/Panel/VBox/NameRow
@onready var name_input: LineEdit = $Center/Panel/VBox/NameRow/NameEdit
@onready var map_row: HBoxContainer = $Center/Panel/VBox/MapRow
@onready var map_select: OptionButton = $Center/Panel/VBox/MapRow/MapSelect
@onready var play_buttons_row: HBoxContainer = $Center/Panel/VBox/ButtonsRow
@onready var solo_btn: Button = $Center/Panel/VBox/ButtonsRow/SoloButton

@onready var story_panel: VBoxContainer = $Center/Panel/VBox/StoryPanel
@onready var multi_panel: VBoxContainer = $Center/Panel/VBox/MultiPanel
@onready var ip_input: LineEdit = $Center/Panel/VBox/MultiPanel/JoinRow/IPEdit
@onready var port_input: LineEdit = $Center/Panel/VBox/MultiPanel/JoinRow/PortEdit
@onready var host_btn: Button = $Center/Panel/VBox/MultiPanel/NetButtonsRow/HostButton
@onready var join_btn: Button = $Center/Panel/VBox/MultiPanel/NetButtonsRow/JoinButton
@onready var start_btn: Button = $Center/Panel/VBox/MultiPanel/HostActionRow/StartButton
@onready var disconnect_btn: Button = $Center/Panel/VBox/MultiPanel/HostActionRow/DisconnectButton

@onready var options_btn: Button = $Center/Panel/VBox/ActionRow/OptionsButton
@onready var fullscreen_btn: Button = $Center/Panel/VBox/ActionRow/FullscreenButton
@onready var quit_btn: Button = $Center/Panel/VBox/ActionRow/QuitButton

@onready var profile_label: Label = $Center/Panel/VBox/SquadCard/SquadVBox/ProfileLabel
@onready var status_label: Label = $Center/Panel/VBox/SquadCard/SquadVBox/StatusLabel
@onready var peers_label: Label = $Center/Panel/VBox/SquadCard/SquadVBox/PeersLabel

var _options_panel: OptionsPanel = null
var _active_tab: int = 0
var _loadout_row: HBoxContainer = null
var _loadout_select: OptionButton = null
var _progression_check: CheckButton = null
var _back_menu_btn: Button = null


func _ready() -> void:
	theme = FrontlineTheme.build_theme()
	var bg_shade := get_node_or_null("Backdrop") as ColorRect
	if bg_shade != null:
		bg_shade.color = Color(0.02, 0.03, 0.05, 0.14)
	var left_shade := get_node_or_null("LeftShade") as ColorRect
	if left_shade != null:
		left_shade.color = Color(0.02, 0.03, 0.05, 0.54)
	main_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.03, 0.04, 0.06, 0.80), Color(0.95, 0.72, 0.14, 0.65), 1, 3, 20, 16))
	squad_card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.04, 0.06, 0.09, 0.78), Color(0.45, 0.54, 0.62, 0.42), 1, 3, 14, 10))
	solo_btn.add_theme_stylebox_override("normal", FrontlineTheme.make_panel_style(Color(0.09, 0.26, 0.17, 0.92), FrontlineTheme.ACCENT_GREEN, 2, 3, 14, 11))
	title_label.modulate = FrontlineTheme.ACCENT_AMBER
	sub_label.modulate = FrontlineTheme.ACCENT_CYAN
	status_label.modulate = FrontlineTheme.TEXT_MUTED
	if profile_label != null:
		profile_label.modulate = FrontlineTheme.ACCENT_AMBER
	var disp_f: Font = FrontlineTheme.get_display_font()
	if disp_f != null:
		title_label.add_theme_font_override("font", disp_f)
		for d_btn: Button in [tab_play_btn, tab_story_btn, tab_multi_btn, solo_btn, start_btn]:
			if d_btn != null:
				d_btn.add_theme_font_override("font", disp_f)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		name_input.text = SaveManager.get_player_name()
		_play_entrance_animation()
	_build_loadout_selector()
	_refresh_profile_summary()
	_rebuild_story_cards()

	tab_play_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		_switch_tab(0)
	)
	tab_story_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		_switch_tab(1)
	)
	tab_multi_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		_switch_tab(2)
	)

	solo_btn.pressed.connect(_on_solo_pressed)
	host_btn.pressed.connect(_on_host_pressed)
	join_btn.pressed.connect(_on_join_pressed)
	start_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		start_match_requested.emit(get_selected_map_id())
	)
	disconnect_btn.pressed.connect(_on_disconnect_pressed)

	if fullscreen_btn != null:
		fullscreen_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"ui_click", 0.03)
			var fs: bool = InputDeviceManager.toggle_fullscreen()
			SaveManager.update_settings(_get_player_name(), AudioManager.master_volume_linear, AudioManager.is_muted, fs)
		)
		InputDeviceManager.fullscreen_changed.connect(_on_fullscreen_changed)
		_on_fullscreen_changed(InputDeviceManager.is_fullscreen())

	_options_panel = OptionsPanel.new()
	add_child(_options_panel)
	_options_panel.closed.connect(func() -> void:
		if options_btn != null:
			options_btn.grab_focus()
	)
	if options_btn != null:
		options_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"ui_click", 0.03)
			if _options_panel != null:
				_options_panel.open_panel()
		)
	if quit_btn != null:
		quit_btn.pressed.connect(func() -> void:
			get_tree().quit(0)
		)
	var action_row := get_node_or_null("Center/Panel/VBox/ActionRow") as HBoxContainer
	if action_row != null:
		_back_menu_btn = Button.new()
		_back_menu_btn.name = "BackToMenuButton"
		_back_menu_btn.text = "← MENU"
		_back_menu_btn.custom_minimum_size = Vector2(110, 0)
		_back_menu_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"ui_click", 0.03)
			back_to_menu_requested.emit()
		)
		_back_menu_btn.mouse_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_hover", 0.04))
		action_row.add_child(_back_menu_btn)
		action_row.move_child(_back_menu_btn, 0)

	for btn: Button in [tab_play_btn, tab_story_btn, tab_multi_btn, solo_btn, host_btn, join_btn, start_btn, disconnect_btn, options_btn, fullscreen_btn, quit_btn]:
		if btn != null:
			btn.mouse_entered.connect(func() -> void: AudioManager.play_sfx(&"ui_hover", 0.04))

	SaveManager.profile_updated.connect(func() -> void:
		_refresh_profile_summary()
		_rebuild_story_cards()
	)
	NetworkManager.lobby_peers_updated.connect(_on_lobby_peers_updated)
	NetworkManager.peer_pings_updated.connect(func(_pings: Dictionary) -> void:
		_on_lobby_peers_updated(NetworkManager.connected_peers)
	)
	NetworkManager.connection_succeeded.connect(_on_connection_succeeded)
	NetworkManager.connection_failed.connect(_on_connection_failed)
	NetworkManager.server_disconnected.connect(_on_server_disconnected)

	_switch_tab(0)
	_refresh_buttons(false)
	if visible and not DisplayServer.get_name().to_lower().contains("headless"):
		solo_btn.grab_focus()


func open_mode_tab(tab_idx: int) -> void:
	visible = true
	_switch_tab(clampi(tab_idx, 0, 2))
	if not DisplayServer.get_name().to_lower().contains("headless"):
		if tab_idx == 2 and host_btn != null:
			host_btn.grab_focus()
		elif solo_btn != null:
			solo_btn.grab_focus()


func _play_entrance_animation() -> void:
	if main_panel == null:
		return
	main_panel.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(main_panel, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	if logo_rect != null:
		logo_rect.pivot_offset = Vector2(36.0, 36.0)
		logo_rect.scale = Vector2(0.84, 0.84)
		tw.tween_property(logo_rect, "scale", Vector2.ONE, 0.50).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _switch_tab(tab_idx: int) -> void:
	_active_tab = tab_idx
	name_row.visible = (tab_idx != 1)
	map_row.visible = (tab_idx != 1)
	if _loadout_row != null:
		_loadout_row.visible = (tab_idx != 1)
	if _progression_check != null:
		_progression_check.visible = (tab_idx != 1)
	play_buttons_row.visible = (tab_idx == 0)
	story_panel.visible = (tab_idx == 1)
	multi_panel.visible = (tab_idx == 2)
	squad_card.visible = (tab_idx != 1)

	var tabs: Array[Button] = [tab_play_btn, tab_story_btn, tab_multi_btn]
	for i: int in range(tabs.size()):
		if tabs[i] == null:
			continue
		if i == tab_idx:
			tabs[i].add_theme_stylebox_override("normal", FrontlineTheme.make_panel_style(Color(0.14, 0.22, 0.34, 0.98), FrontlineTheme.ACCENT_AMBER, 2, 4, 12, 8))
			tabs[i].modulate = FrontlineTheme.ACCENT_AMBER
		else:
			tabs[i].remove_theme_stylebox_override("normal")
			tabs[i].modulate = FrontlineTheme.TEXT_MAIN

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var target_ctrl: Control = play_buttons_row if tab_idx == 0 else (story_panel if tab_idx == 1 else multi_panel)
		target_ctrl.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(target_ctrl, "modulate:a", 1.0, 0.20)


func _rebuild_story_cards() -> void:
	if story_panel == null:
		return
	for child: Node in story_panel.get_children():
		child.queue_free()

	var unlocked_idx: int = SaveManager.get_unlocked_story_mission()
	for m: Dictionary in StoryMissionCatalog.get_missions():
		var m_idx: int = int(m.get("index", 1))
		var is_unlocked: bool = m_idx <= unlocked_idx
		var is_done: bool = SaveManager.is_story_mission_completed(m_idx)

		var card := PanelContainer.new()
		var border_col: Color = FrontlineTheme.ACCENT_GREEN if is_done else (FrontlineTheme.ACCENT_CYAN if is_unlocked else FrontlineTheme.BORDER_SUBTLE)
		card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.06, 0.09, 0.14, 0.92), border_col, 1, 4, 12, 8))
		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var info_v := VBoxContainer.new()
		info_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_v.add_theme_constant_override("separation", 2)
		hbox.add_child(info_v)

		var t_lbl := Label.new()
		var badge: String = " [CONCLUÍDA]" if is_done else (" [DISPONÍVEL]" if is_unlocked else " [BLOQUEADA]")
		t_lbl.text = "%s%s" % [str(m.get("title", "Missão")), badge]
		t_lbl.modulate = border_col
		t_lbl.add_theme_font_size_override("font_size", 13)
		info_v.add_child(t_lbl)

		var b_lbl := Label.new()
		b_lbl.text = "%s — %s" % [str(m.get("map_label", "")), str(m.get("briefing", ""))]
		b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b_lbl.add_theme_font_size_override("font_size", 11)
		b_lbl.modulate = FrontlineTheme.TEXT_MUTED
		info_v.add_child(b_lbl)

		var launch_btn := Button.new()
		launch_btn.text = "INICIAR" if is_unlocked else "BLOQUEADA"
		launch_btn.disabled = not is_unlocked
		launch_btn.custom_minimum_size = Vector2(105, 0)
		var captured_idx: int = m_idx
		launch_btn.pressed.connect(func() -> void:
			AudioManager.play_sfx(&"ui_click", 0.03)
			_persist_local_name()
			story_mission_requested.emit(_get_player_name(), captured_idx)
		)
		hbox.add_child(launch_btn)
		story_panel.add_child(card)


func get_selected_map_id() -> StringName:
	if map_select == null:
		return &"outpost_alpha"
	var idx: int = clampi(map_select.selected, 0, MAP_IDS.size() - 1)
	return MAP_IDS[idx]


func _refresh_profile_summary() -> void:
	if profile_label == null:
		return
	var c: Dictionary = SaveManager.get_career()
	profile_label.text = "Patente: %s (Nv %d • %d XP) | Vitórias: %d | Abates: %d | Recorde: %d pts" % [
		SaveManager.get_rank_title(),
		int(c.get("commander_rank", 1)),
		int(c.get("command_xp", 0)),
		int(c.get("victories", 0)),
		int(c.get("total_kills", 0)),
		int(c.get("best_score", 0)),
	]


func _persist_local_name() -> void:
	if not DisplayServer.get_name().to_lower().contains("headless"):
		SaveManager.update_settings(
			_get_player_name(),
			AudioManager.master_volume_linear,
			AudioManager.is_muted,
			InputDeviceManager.is_fullscreen()
		)


func _on_solo_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	_persist_local_name()
	solo_match_requested.emit(_get_player_name(), get_selected_map_id())


func _on_host_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	_persist_local_name()
	var port: int = int(port_input.text) if port_input.text.is_valid_int() else NetworkManager.DEFAULT_PORT
	var err: Error = NetworkManager.host_game(port, NetworkManager.MAX_PLAYERS, _get_player_name())
	if err == OK:
		var lan_ips: PackedStringArray = NetworkManager.get_local_lan_ips()
		var lan_hint: String = (" • LAN: %s" % lan_ips[0]) if not lan_ips.is_empty() else ""
		status_label.text = "Sala criada na porta %d%s. Aguardando esquadrão (1–4)..." % [port, lan_hint]
		status_label.modulate = FrontlineTheme.ACCENT_GREEN
		_refresh_buttons(true)
	else:
		status_label.text = "Erro ao criar sala (código %d)." % err
		status_label.modulate = FrontlineTheme.ACCENT_RED


func _on_join_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	_persist_local_name()
	var ip: String = ip_input.text.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	var port: int = int(port_input.text) if port_input.text.is_valid_int() else NetworkManager.DEFAULT_PORT
	var err: Error = NetworkManager.join_game(ip, port, _get_player_name())
	if err == OK:
		status_label.text = "Conectando a %s:%d..." % [ip, port]
		status_label.modulate = FrontlineTheme.ACCENT_CYAN
		_refresh_buttons(true)
	else:
		status_label.text = "Falha ao iniciar conexão (código %d)." % err
		status_label.modulate = FrontlineTheme.ACCENT_RED


func _on_disconnect_pressed() -> void:
	AudioManager.play_sfx(&"ui_click", 0.03)
	NetworkManager.disconnect_game()
	status_label.text = "Desconectado."
	status_label.modulate = FrontlineTheme.TEXT_MUTED
	peers_label.text = "Esquadrão em espera (0/4)"
	_refresh_buttons(false)


func _on_lobby_peers_updated(peers: Dictionary) -> void:
	if peers.is_empty():
		peers_label.text = "Esquadrão em espera (0/4)"
		return
	var names: PackedStringArray = []
	var ids: Array = peers.keys()
	ids.sort()
	for pid_v: Variant in ids:
		var pid: int = int(pid_v)
		var info: Dictionary = peers[pid_v]
		var ping_txt: String = ""
		if NetworkManager.is_network_session_active:
			if pid == 1:
				ping_txt = " • HOST 0 ms"
			else:
				var p_ms: int = NetworkManager.get_peer_ping_ms(pid)
				ping_txt = " • %d ms" % p_ms if p_ms >= 0 else " • -- ms"
		var w_idx: int = clampi(int(info.get("primary_weapon", 0)), 0, LOADOUT_TAGS.size() - 1)
		names.append("%s [%s] (ID %d%s)" % [str(info.get("name", "Soldado")), LOADOUT_TAGS[w_idx], pid, ping_txt])
	peers_label.text = "Esquadrão ativo (%d/4): %s" % [ids.size(), ", ".join(names)]
	start_btn.disabled = not (NetworkManager.is_host() and NetworkManager.is_network_session_active)


func _build_loadout_selector() -> void:
	var vbox := get_node_or_null("Center/Panel/VBox") as VBoxContainer
	if vbox == null or map_row == null:
		return
	_loadout_row = HBoxContainer.new()
	_loadout_row.name = "LoadoutRow"
	_loadout_row.add_theme_constant_override("separation", 10)
	var lbl := Label.new()
	lbl.text = "Arma Inicial:"
	lbl.custom_minimum_size = Vector2(118, 0)
	lbl.modulate = FrontlineTheme.TEXT_MAIN
	_loadout_row.add_child(lbl)

	_loadout_select = OptionButton.new()
	_loadout_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for w_name: String in LOADOUT_NAMES:
		_loadout_select.add_item(w_name)
	var saved_idx: int = SaveManager.get_primary_weapon_index()
	_loadout_select.select(saved_idx)
	NetworkManager.set_local_primary_weapon(saved_idx)
	_loadout_select.item_selected.connect(func(idx: int) -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		SaveManager.set_setting("primary_weapon_index", idx)
		NetworkManager.set_local_primary_weapon(idx)
	)
	_loadout_row.add_child(_loadout_select)
	vbox.add_child(_loadout_row)
	vbox.move_child(_loadout_row, map_row.get_index() + 1)

	# SP17: Alternador de Progressão Roguelike (Pistola Inicial -> Arma Elemental por Estágio)
	_progression_check = CheckButton.new()
	_progression_check.name = "ProgressionModeCheck"
	_progression_check.text = "Progressão Roguelike: Pistola M9-X → Arma Elemental por Estágio"
	_progression_check.button_pressed = SaveManager.is_arsenal_progression_enabled()
	_loadout_select.disabled = _progression_check.button_pressed
	_progression_check.toggled.connect(func(enabled: bool) -> void:
		AudioManager.play_sfx(&"ui_click", 0.03)
		SaveManager.set_setting("arsenal_progression_mode", enabled)
		if _loadout_select != null:
			_loadout_select.disabled = enabled
	)
	vbox.add_child(_progression_check)
	vbox.move_child(_progression_check, _loadout_row.get_index() + 1)


func _on_connection_succeeded() -> void:
	status_label.text = "Conectado ao Host! Aguardando início da missão."
	status_label.modulate = FrontlineTheme.ACCENT_GREEN
	_refresh_buttons(true)


func _on_connection_failed() -> void:
	status_label.text = "Conexão falhou."
	status_label.modulate = FrontlineTheme.ACCENT_RED
	_refresh_buttons(false)


func _on_server_disconnected() -> void:
	status_label.text = "Host desconectado."
	status_label.modulate = FrontlineTheme.ACCENT_AMBER
	_refresh_buttons(false)


func _refresh_buttons(in_session: bool) -> void:
	solo_btn.disabled = in_session
	host_btn.disabled = in_session
	join_btn.disabled = in_session
	if map_select != null:
		map_select.disabled = in_session and not NetworkManager.is_host()
	disconnect_btn.disabled = not in_session
	start_btn.disabled = not (in_session and NetworkManager.is_host())


func _get_player_name() -> String:
	var txt: String = name_input.text.strip_edges()
	return txt if not txt.is_empty() else "Soldado"


func _on_fullscreen_changed(is_fs: bool) -> void:
	if fullscreen_btn != null:
		fullscreen_btn.text = "JANELA (F11)" if is_fs else "TELA CHEIA (F11)"
