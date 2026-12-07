class_name HUDUI
extends Control
## HUD sci-fi militar completo (Etapa 5): indicadores direcionais de borda, timer 30s com skip,
## prompts contextuais dinâmicos, suporte completo a controle Xbox, seleção 1-de-3 e menu de pausa.

signal return_to_lobby_pressed

const BUILD_COSTS: Array[int] = [75, 135, 95, 45]
const BUILD_NAMES: Array[String] = ["METRALH.", "CANHÃO", "GELO", "BARREIRA"]
const WEAPON_SHORT_NAMES: Array[String] = ["ASSALTO", "PLASMA", "GRANADAS", "SNIPER", "M9-X"]
const WEAPON_ROLE_TAGS: Array[String] = ["BALÍSTICO", "ENERGIA", "EXPLOSIVO AoE", "PERFURANTE", "PISTOLA TÁTICA"]
const WEAPON_ACCENT_COLORS: Array[Color] = [
	Color(0.96, 0.72, 0.14),
	Color(0.18, 0.85, 0.98),
	Color(1.00, 0.48, 0.15),
	Color(0.90, 0.95, 1.00),
	Color(0.84, 0.88, 0.94),
]
const WEAPON_ICON_IDS: Array[StringName] = [&"assault", &"plasma", &"grenade_launcher", &"sniper", &"assault"]
const BUILD_ICON_IDS: Array[StringName] = [&"auto_turret", &"cannon_turret", &"freeze_turret", &"defense_barrier"]

var _match_world: MatchWorld = null
var _alert_timer: float = 0.0
var _delta_timer: float = 0.0
var _current_wallet: int = 160
var _latest_scoreboard: Array[Dictionary] = []
var _current_phase_id: int = WaveDirector.Phase.PREPARATION
var _current_timer_left: float = 30.0
var _offered_card_ids: Array[StringName] = []
var _offered_weapon_drafts: Array[Dictionary] = []
var _card_buttons: Array[Button] = []
var _card_reroll_btn: Button = null
var _damage_flash_alpha: float = 0.0
var _options_panel: OptionsPanel = null
var _pause_options_btn: Button = null
var _turret_cap_lbl: Label = null
var _turret_cap_sub_lbl: Label = null
var _zoom_badge_lbl: Label = null
var _net_telemetry_lbl: Label = null
var _marksman_badge_lbl: Label = null
var weapon_wheel_overlay: WeaponWheelOverlay = null
var chrono_warp_overlay: ChronoWarpOverlay = null
var _last_known_turret_cap: int = 2
var _radio_panel: PanelContainer = null
var _radio_speaker_lbl: Label = null
var _radio_msg_lbl: Label = null
var _radio_timer: float = 0.0
var _story_obj_lbl: Label = null
var _field_card: PanelContainer
var _field_title: Label
var _field_timer: Label
var _field_reward: Label
var _field_progress: ProgressBar
var _field_kind: StringName = &""
var _act_banner: PanelContainer
var _act_banner_title: Label
var _act_banner_subtitle: Label
var _act_tween: Tween
var pause_tabs: TabContainer = null
var _pause_guide_grid: GridContainer = null
var _pause_guide_scroll: ScrollContainer
var _pause_mode_badge: Label = null
var _pause_toggle_device_btn: Button = null
var _pause_preview_gamepad: bool = false
var _pause_zoom_lbl: Label = null
var _pause_cam_mode_btn: Button = null
var _weapon_role_lbl: Label = null
var _ammo_bar: ProgressBar = null
var _stamina_bar: ProgressBar = null
var _oxygen_bar: ProgressBar = null
var _oxygen_lbl: Label = null
var _underwater_overlay: ColorRect = null
var _underwater_mat: ShaderMaterial = null
var _underwater_blend: float = 0.0
var _weapon_slot_cards: Array[PanelContainer] = []
var _weapon_slot_labels: Array[Label] = []
var _card_picker_backdrop: ColorRect = null
var _hazard_lava_active: bool = false
var _hazard_water_active: bool = false
var _hazard_pulse_t: float = 0.0
var _hazard_banner: PanelContainer = null
var _hazard_banner_lbl: Label = null
var _warp_overlay: PanelContainer = null
var _warp_biome_lbl: Label = null
var _warp_bar: ProgressBar = null
var _active_weapon_icon: HUDTacticalIcon = null
var _equip_icons: Array[HUDTacticalIcon] = []
var _build_icons: Array[HUDTacticalIcon] = []
var _pad_cam_combo_used: bool = false

@onready var core_panel: PanelContainer = $CorePanel
@onready var core_state_badge: Label = $CorePanel/VBox/HeaderRow/StateBadge
@onready var core_shield_bar: ProgressBar = $CorePanel/VBox/ShieldRow/ShieldBar
@onready var core_shield_val: Label = $CorePanel/VBox/ShieldRow/ShieldVal
@onready var core_hull_bar: ProgressBar = $CorePanel/VBox/HullRow/HullBar
@onready var core_hull_val: Label = $CorePanel/VBox/HullRow/HullVal

@onready var wave_stack: VBoxContainer = $TopLeftStatus
@onready var wave_panel: PanelContainer = $TopLeftStatus/WavePanel
@onready var wave_label: Label = $TopLeftStatus/WavePanel/VBox/TopRow/WaveLabel
@onready var timer_label: Label = $TopLeftStatus/WavePanel/VBox/TopRow/TimerLabel
@onready var phase_label: Label = $TopLeftStatus/WavePanel/VBox/PhaseLabel
@onready var enemies_label: Label = $TopLeftStatus/WavePanel/VBox/EnemiesLabel
@onready var skip_prep_btn: Button = $TopLeftStatus/WavePanel/VBox/SkipPrepButton

@onready var radar_panel: PanelContainer = $RadarPanel
@onready var radar_hint_lbl: Label = $RadarPanel/VBox/HintLabel
@onready var minimap: TacticalMinimap = $RadarPanel/VBox/TacticalMinimap
@onready var crosshair: CrosshairOverlay = $CrosshairOverlay
@onready var damage_overlay: ColorRect = $DamageOverlay
@onready var edge_indicators: TacticalEdgeIndicators = $EdgeIndicators

@onready var boss_bar_panel: PanelContainer = $BossBarPanel
@onready var boss_name_lbl: Label = $BossBarPanel/VBox/TopRow/BossNameLabel
@onready var boss_phase_lbl: Label = $BossBarPanel/VBox/TopRow/BossPhaseLabel
@onready var boss_hp_bar: ProgressBar = $BossBarPanel/VBox/BossHPBar

@onready var alert_panel: PanelContainer = $AlertPanel
@onready var alert_label: Label = $AlertPanel/AlertLabel
@onready var context_panel: PanelContainer = $ContextPromptPanel
@onready var context_label: Label = $ContextPromptPanel/ContextLabel

@onready var soldier_panel: PanelContainer = $BottomLeftSoldier
@onready var player_hp_bar: ProgressBar = $BottomLeftSoldier/VBox/HPBarRow/HPBar
@onready var player_hp_val: Label = $BottomLeftSoldier/VBox/HPBarRow/HPVal
@onready var weapon_name_lbl: Label = $BottomLeftSoldier/VBox/WeaponRow/WeaponDetails/WeaponName
@onready var ammo_val_lbl: Label = $BottomLeftSoldier/VBox/WeaponRow/AmmoValue
@onready var weapon_chips_lbl: Label = $BottomLeftSoldier/VBox/WeaponChips
@onready var dash_label: Label = $BottomLeftSoldier/VBox/SubRow/DashLabel
@onready var cards_count_lbl: Label = $BottomLeftSoldier/VBox/CardsCountLabel

@onready var dock_panel: PanelContainer = $BottomCenterDock
@onready var equip1_card: PanelContainer = $BottomCenterDock/VBox/SlotsRow/Equip1Card
@onready var equip1_lbl: Label = $BottomCenterDock/VBox/SlotsRow/Equip1Card/Label
@onready var equip2_card: PanelContainer = $BottomCenterDock/VBox/SlotsRow/Equip2Card
@onready var equip2_lbl: Label = $BottomCenterDock/VBox/SlotsRow/Equip2Card/Label
@onready var build_cards: Array[PanelContainer] = [
	$BottomCenterDock/VBox/SlotsRow/Build1Card,
	$BottomCenterDock/VBox/SlotsRow/Build2Card,
	$BottomCenterDock/VBox/SlotsRow/Build3Card,
	$BottomCenterDock/VBox/SlotsRow/Build4Card,
]
@onready var build_labels: Array[Label] = [
	$BottomCenterDock/VBox/SlotsRow/Build1Card/Label,
	$BottomCenterDock/VBox/SlotsRow/Build2Card/Label,
	$BottomCenterDock/VBox/SlotsRow/Build3Card/Label,
	$BottomCenterDock/VBox/SlotsRow/Build4Card/Label,
]
@onready var action_hint_lbl: Label = $BottomCenterDock/VBox/ActionHintLabel

@onready var wallet_panel: PanelContainer = $BottomRightWallet
@onready var scrap_value_lbl: Label = $BottomRightWallet/VBox/ScrapValue
@onready var scrap_delta_lbl: Label = $BottomRightWallet/VBox/ScrapDelta

@onready var scoreboard_panel: PanelContainer = $ScoreboardPanel
@onready var scoreboard_list: VBoxContainer = $ScoreboardPanel/VBox/RowsContainer
@onready var tx_log_lbl: Label = $ScoreboardPanel/VBox/TxLogLabel

@onready var card_picker_panel: PanelContainer = $CardPickerPanel
@onready var card_picker_sub: Label = $CardPickerPanel/VBox/Sub
@onready var cards_row: HBoxContainer = $CardPickerPanel/VBox/CardsRow

@onready var pause_panel: PanelContainer = $PausePanel
@onready var pause_controls_guide: Label = $PausePanel/VBox/ControlsGuide
@onready var vol_down_btn: Button = $PausePanel/VBox/AudioRow/VolumeDownButton
@onready var vol_label: Label = $PausePanel/VBox/AudioRow/VolumeLabel
@onready var vol_up_btn: Button = $PausePanel/VBox/AudioRow/VolumeUpButton
@onready var mute_btn: Button = $PausePanel/VBox/AudioRow/MuteButton
@onready var pause_resume_btn: Button = $PausePanel/VBox/ButtonsRow/ResumeButton
@onready var pause_fullscreen_btn: Button = $PausePanel/VBox/ButtonsRow/FullscreenButton
@onready var pause_lobby_btn: Button = $PausePanel/VBox/ButtonsRow/LobbyButton

@onready var result_panel: PanelContainer = $ResultPanel
@onready var result_title: Label = $ResultPanel/VBox/ResultTitle
@onready var result_summary: Label = $ResultPanel/VBox/ResultSummary
@onready var back_to_lobby_btn: Button = $ResultPanel/VBox/BackButton


func _ready() -> void:
	theme = FrontlineTheme.build_theme()
	_apply_custom_styles()

	EventBus.core_status_changed.connect(_on_core_status_changed)
	EventBus.core_under_attack.connect(_on_core_under_attack)
	EventBus.phase_changed.connect(_on_phase_changed)
	EventBus.phase_timer_updated.connect(_on_phase_timer_updated)
	EventBus.wallet_updated.connect(_on_wallet_updated)
	EventBus.scoreboard_updated.connect(_on_scoreboard_updated)
	EventBus.structure_event.connect(_on_structure_event)
	EventBus.player_life_state_changed.connect(_on_player_life_state_changed)
	EventBus.cards_offered.connect(_on_cards_offered)
	EventBus.card_selected.connect(_on_card_selected)
	EventBus.boss_warning_triggered.connect(_on_boss_warning)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.local_player_damaged.connect(_on_local_player_damaged)
	EventBus.radio_transmission_received.connect(_on_radio_transmission)
	EventBus.story_objective_updated.connect(_on_story_objective_updated)
	EventBus.field_objective_updated.connect(_on_field_objective_updated)
	EventBus.field_objective_resolved.connect(_on_field_objective_resolved)
	EventBus.act_changed.connect(_on_act_changed)
	EventBus.super_horde_started.connect(_on_super_horde_started)
	EventBus.wave_readiness_changed.connect(_on_wave_readiness_changed)
	EventBus.local_hazard_state_changed.connect(_on_local_hazard_state_changed)
	EventBus.stage_transition_started.connect(_on_stage_transition_started)
	EventBus.stage_portal_spawned.connect(_on_stage_portal_spawned)
	EventBus.loadout_feedback.connect(_on_loadout_feedback)
	EventBus.weapon_draft_offered.connect(_on_weapon_draft_offered)
	EventBus.weapon_draft_selected.connect(_on_weapon_draft_selected)
	InputDeviceManager.input_mode_changed.connect(_on_input_mode_changed)
	InputDeviceManager.fullscreen_changed.connect(_on_fullscreen_changed)

	if back_to_lobby_btn != null:
		back_to_lobby_btn.pressed.connect(func() -> void: return_to_lobby_pressed.emit())
	if skip_prep_btn != null:
		skip_prep_btn.pressed.connect(_on_skip_prep_pressed)
	if pause_resume_btn != null:
		pause_resume_btn.pressed.connect(func() -> void: pause_panel.visible = false)
	if pause_fullscreen_btn != null:
		pause_fullscreen_btn.pressed.connect(func() -> void: InputDeviceManager.toggle_fullscreen())
	if pause_lobby_btn != null:
		pause_lobby_btn.pressed.connect(func() -> void: return_to_lobby_pressed.emit())
	if vol_down_btn != null:
		vol_down_btn.pressed.connect(func() -> void: _adjust_volume(-0.1))
	if vol_up_btn != null:
		vol_up_btn.pressed.connect(func() -> void: _adjust_volume(0.1))
	if mute_btn != null:
		mute_btn.pressed.connect(func() -> void:
			AudioManager.toggle_mute()
			SaveManager.save_audio_settings()
			_refresh_audio_controls()
		)

	scoreboard_panel.visible = false
	card_picker_panel.visible = false
	pause_panel.visible = false
	result_panel.visible = false
	alert_panel.visible = false
	context_panel.visible = false
	boss_bar_panel.visible = false

	_options_panel = OptionsPanel.new()
	add_child(_options_panel)
	_options_panel.closed.connect(func() -> void:
		if pause_panel.visible and _pause_options_btn != null:
			_pause_options_btn.grab_focus()
		_refresh_audio_controls()
		_refresh_control_prompts()
	)
	var pause_btn_row := get_node_or_null("PausePanel/VBox/ButtonsRow") as HBoxContainer
	if pause_btn_row != null:
		_pause_options_btn = Button.new()
		_pause_options_btn.name = "OptionsButton"
		_pause_options_btn.text = "OPÇÕES"
		_pause_options_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_pause_options_btn.pressed.connect(func() -> void:
			if _options_panel != null:
				_options_panel.open_panel()
		)
		pause_btn_row.add_child(_pause_options_btn)

	var wallet_vbox := get_node_or_null("BottomRightWallet/VBox") as VBoxContainer
	if wallet_vbox != null:
		_turret_cap_lbl = Label.new()
		_turret_cap_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_turret_cap_lbl.add_theme_font_size_override("font_size", 13)
		var disp_f: Font = FrontlineTheme.get_display_font()
		if disp_f != null:
			_turret_cap_lbl.add_theme_font_override("font", disp_f)
		_turret_cap_lbl.modulate = FrontlineTheme.ACCENT_CYAN
		_turret_cap_lbl.text = "REDE DO CORE: 0 / 4 TORRES"
		wallet_vbox.add_child(_turret_cap_lbl)

		_turret_cap_sub_lbl = Label.new()
		_turret_cap_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_turret_cap_sub_lbl.add_theme_font_size_override("font_size", 11)
		_turret_cap_sub_lbl.modulate = FrontlineTheme.TEXT_MUTED
		_turret_cap_sub_lbl.text = "Próx. +1 slot na Onda 02"
		wallet_vbox.add_child(_turret_cap_sub_lbl)

	var radar_vbox := get_node_or_null("RadarPanel/VBox") as VBoxContainer
	if radar_vbox != null:
		_zoom_badge_lbl = Label.new()
		_zoom_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_zoom_badge_lbl.add_theme_font_size_override("font_size", 10)
		_zoom_badge_lbl.modulate = FrontlineTheme.ACCENT_CYAN
		_zoom_badge_lbl.text = "CÂM 322° • ZOOM 100%\n[RMB/MMB | ◄► | HOME]"
		radar_vbox.add_child(_zoom_badge_lbl)

		_net_telemetry_lbl = Label.new()
		_net_telemetry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_net_telemetry_lbl.add_theme_font_size_override("font_size", 10)
		_net_telemetry_lbl.modulate = FrontlineTheme.ACCENT_CYAN
		_net_telemetry_lbl.text = "60 FPS  •  SOLO OFFLINE"
		radar_vbox.add_child(_net_telemetry_lbl)

	_build_organized_pause_tabs()
	_build_weapon_hud_enhancements()
	_apply_mockup_m5_layout()
	_build_card_picker_backdrop()
	_build_stage14_hud_overlays()
	_build_act_banner()

	_refresh_audio_controls()
	_on_fullscreen_changed(InputDeviceManager.is_fullscreen())
	_refresh_control_prompts()
	_refresh_build_cards(false, 0)

	var wave_vbox: VBoxContainer = $TopLeftStatus/WavePanel/VBox
	if wave_vbox != null:
		_story_obj_lbl = Label.new()
		_story_obj_lbl.visible = false
		_story_obj_lbl.add_theme_font_size_override("font_size", 11)
		_story_obj_lbl.modulate = FrontlineTheme.ACCENT_AMBER
		_story_obj_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		wave_vbox.add_child(_story_obj_lbl)
		_build_field_objective_card(wave_vbox)

	_radio_panel = PanelContainer.new()
	_radio_panel.visible = false
	_radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.04, 0.08, 0.13, 0.92), FrontlineTheme.ACCENT_CYAN, 2, 4, 12, 8))
	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 3)
	_radio_panel.add_child(r_vbox)
	_radio_speaker_lbl = Label.new()
	_radio_speaker_lbl.add_theme_font_size_override("font_size", 11)
	_radio_speaker_lbl.modulate = FrontlineTheme.ACCENT_AMBER
	r_vbox.add_child(_radio_speaker_lbl)
	_radio_msg_lbl = Label.new()
	_radio_msg_lbl.add_theme_font_size_override("font_size", 12)
	_radio_msg_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r_vbox.add_child(_radio_msg_lbl)
	wave_stack.add_child(_radio_panel)


func _exit_tree() -> void:
	InputDeviceManager.ui_modal_open = false


func _input(event: InputEvent) -> void:
	if InputDeviceManager.match_loading:
		return
	if not InputDeviceManager.is_gameplay_input_blocked() and minimap != null:
		if InputMap.has_action(&"bio_scanner_pulse") and event.is_action_pressed(&"bio_scanner_pulse", false):
			minimap.trigger_bio_scanner_pulse(true)
			get_viewport().set_input_as_handled()
			return
	if card_picker_panel.visible and not _offered_weapon_drafts.is_empty():
		if event is InputEventJoypadButton and event.pressed:
			var jbd := event as InputEventJoypadButton
			if jbd.button_index == JOY_BUTTON_X and _offered_weapon_drafts.size() >= 1:
				get_viewport().set_input_as_handled()
				_pick_weapon_draft(0)
				return
			elif jbd.button_index == JOY_BUTTON_Y and _offered_weapon_drafts.size() >= 2:
				get_viewport().set_input_as_handled()
				_pick_weapon_draft(1)
				return
			elif jbd.button_index == JOY_BUTTON_B and _offered_weapon_drafts.size() >= 3:
				get_viewport().set_input_as_handled()
				_pick_weapon_draft(2)
				return
		elif event is InputEventKey and event.pressed and not event.echo:
			var kcd: int = (event as InputEventKey).keycode
			if kcd == KEY_1 and _offered_weapon_drafts.size() >= 1:
				get_viewport().set_input_as_handled()
				_pick_weapon_draft(0)
				return
			elif kcd == KEY_2 and _offered_weapon_drafts.size() >= 2:
				get_viewport().set_input_as_handled()
				_pick_weapon_draft(1)
				return
			elif kcd == KEY_3 and _offered_weapon_drafts.size() >= 3:
				get_viewport().set_input_as_handled()
				_pick_weapon_draft(2)
				return
	if card_picker_panel.visible and not _offered_card_ids.is_empty():
		if event is InputEventJoypadButton and event.pressed:
			var jb := event as InputEventJoypadButton
			if jb.button_index == JOY_BUTTON_X and _offered_card_ids.size() >= 1:
				get_viewport().set_input_as_handled()
				_pick_card(_offered_card_ids[0])
				return
			elif jb.button_index == JOY_BUTTON_Y and _offered_card_ids.size() >= 2:
				get_viewport().set_input_as_handled()
				_pick_card(_offered_card_ids[1])
				return
			elif jb.button_index == JOY_BUTTON_B and _offered_card_ids.size() >= 3:
				get_viewport().set_input_as_handled()
				_pick_card(_offered_card_ids[2])
				return
			elif jb.button_index == JOY_BUTTON_LEFT_SHOULDER:
				get_viewport().set_input_as_handled()
				_request_card_reroll()
				return
		elif event is InputEventKey and event.pressed and not event.echo:
			var kc: int = (event as InputEventKey).keycode
			if kc == KEY_1 and _offered_card_ids.size() >= 1:
				get_viewport().set_input_as_handled()
				_pick_card(_offered_card_ids[0])
				return
			elif kc == KEY_2 and _offered_card_ids.size() >= 2:
				get_viewport().set_input_as_handled()
				_pick_card(_offered_card_ids[1])
				return
			elif kc == KEY_3 and _offered_card_ids.size() >= 3:
				get_viewport().set_input_as_handled()
				_pick_card(_offered_card_ids[2])
				return
			elif kc == KEY_R:
				get_viewport().set_input_as_handled()
				_request_card_reroll()
				return

	if pause_panel.visible and (_options_panel == null or not _options_panel.visible):
		if event is InputEventJoypadButton and event.pressed:
			var pb := event as InputEventJoypadButton
			if pb.button_index == JOY_BUTTON_B:
				get_viewport().set_input_as_handled()
				pause_panel.visible = false
				return
			elif pb.button_index == JOY_BUTTON_LEFT_SHOULDER and pause_tabs != null:
				get_viewport().set_input_as_handled()
				pause_tabs.current_tab = posmod(pause_tabs.current_tab - 1, pause_tabs.get_tab_count())
				return
			elif pb.button_index == JOY_BUTTON_RIGHT_SHOULDER and pause_tabs != null:
				get_viewport().set_input_as_handled()
				pause_tabs.current_tab = (pause_tabs.current_tab + 1) % maxi(1, pause_tabs.get_tab_count())
				return


func _apply_custom_styles() -> void:
	core_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_DARK, FrontlineTheme.ACCENT_CYAN * Color(1, 1, 1, 0.55), 1, 4, 12, 8))
	wave_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_DARK, FrontlineTheme.ACCENT_AMBER * Color(1, 1, 1, 0.65), 1, 4, 12, 6))
	radar_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.02, 0.04, 0.07, 0.56), Color(0.18, 0.52, 0.68, 0.45), 1, 14, 10, 8))
	soldier_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_DARK, FrontlineTheme.BORDER_SUBTLE, 1, 4, 12, 8))
	dock_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_DARK, FrontlineTheme.BORDER_SUBTLE, 1, 4, 10, 7))
	wallet_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_CARD, FrontlineTheme.ACCENT_AMBER, 2, 4, 12, 8))
	context_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.06, 0.11, 0.16, 0.92), FrontlineTheme.ACCENT_CYAN, 2, 4, 12, 6))

	core_shield_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(FrontlineTheme.ACCENT_CYAN))
	core_hull_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(FrontlineTheme.ACCENT_GREEN))
	player_hp_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(FrontlineTheme.ACCENT_GREEN))

	wave_label.modulate = FrontlineTheme.ACCENT_AMBER
	timer_label.modulate = FrontlineTheme.ACCENT_CYAN
	scrap_value_lbl.modulate = FrontlineTheme.ACCENT_AMBER
	scrap_delta_lbl.modulate = FrontlineTheme.TEXT_MUTED
	weapon_chips_lbl.modulate = FrontlineTheme.TEXT_MUTED
	cards_count_lbl.modulate = FrontlineTheme.ACCENT_CYAN
	action_hint_lbl.modulate = FrontlineTheme.TEXT_MUTED
	context_label.modulate = FrontlineTheme.ACCENT_CYAN

	scoreboard_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.04, 0.06, 0.09, 0.94), FrontlineTheme.ACCENT_CYAN, 2, 6, 18, 14))
	card_picker_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.04, 0.06, 0.11, 0.97), FrontlineTheme.ACCENT_AMBER, 2, 6, 20, 16))
	pause_panel.add_theme_stylebox_override("panel", SettingsContentView.make_box(Color(0.052, 0.058, 0.064, 0.94), SettingsContentView.AMBER_HEX, 2, 2, 22, 18))
	result_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.04, 0.06, 0.09, 0.96), FrontlineTheme.ACCENT_AMBER, 2, 6, 22, 18))
	boss_bar_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.09, 0.04, 0.06, 0.94), FrontlineTheme.ACCENT_RED, 2, 5, 12, 6))
	boss_hp_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(FrontlineTheme.ACCENT_RED))
	boss_name_lbl.modulate = FrontlineTheme.ACCENT_RED
	boss_phase_lbl.modulate = FrontlineTheme.ACCENT_AMBER

	var disp_font: Font = FrontlineTheme.get_display_font()
	if disp_font != null:
		for path: NodePath in [
			^"CorePanel/VBox/HeaderRow/Title",
			^"PausePanel/VBox/Title",
			^"ResultPanel/VBox/ResultTitle",
			^"CardPickerPanel/VBox/Header",
		]:
			var lbl := get_node_or_null(path) as Label
			if lbl != null:
				lbl.add_theme_font_override("font", disp_font)
		for l_node: Label in [core_state_badge, wave_label, timer_label, weapon_name_lbl, ammo_val_lbl, scrap_value_lbl, boss_name_lbl]:
			if l_node != null:
				l_node.add_theme_font_override("font", disp_font)


func bind_match_world(mw: MatchWorld) -> void:
	_match_world = mw
	refresh_map_legend()
	if minimap != null:
		minimap.bind_match_world(mw)
	if weapon_wheel_overlay == null:
		weapon_wheel_overlay = WeaponWheelOverlay.new()
		weapon_wheel_overlay.name = "WeaponWheelOverlay"
		add_child(weapon_wheel_overlay)
	weapon_wheel_overlay.bind_systems(mw, minimap)
	if chrono_warp_overlay == null:
		chrono_warp_overlay = ChronoWarpOverlay.new()
		chrono_warp_overlay.name = "ChronoWarpOverlay"
		add_child(chrono_warp_overlay)
	if edge_indicators != null:
		edge_indicators.bind_match_world(mw)
	if _match_world != null:
		if _match_world.building_manager != null:
			_match_world.building_manager.build_feedback.connect(_on_build_feedback)
			_match_world.building_manager.build_mode_changed.connect(_on_build_mode_changed)
		if _match_world.mission_manager != null:
			_match_world.mission_manager.match_ended.connect(_on_match_ended)


func refresh_map_legend() -> void:
	if radar_hint_lbl != null:
		var is_lab: bool = _match_world != null and _match_world.selected_map_id in [CircularLaboratoryBuilder.MAP_ID, ExpeditionLaboratory.MAP_ID]
		radar_hint_lbl.text = "RADAR  •  ◆ SUCATA" if is_lab else "RADAR"


func _process(delta: float) -> void:
	if _alert_timer > 0.0:
		_alert_timer -= delta
		if _alert_timer <= 0.0:
			alert_panel.visible = false

	if _radio_timer > 0.0:
		_radio_timer -= delta
		if _radio_timer <= 0.0 and _radio_panel != null:
			_radio_panel.visible = false

	if _delta_timer > 0.0:
		_delta_timer -= delta
		if _delta_timer <= 0.0:
			scrap_delta_lbl.text = "SUCATAS"
			scrap_delta_lbl.modulate = FrontlineTheme.TEXT_MUTED

	if _damage_flash_alpha > 0.0:
		_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * 1.4)

	if damage_overlay != null:
		if _hazard_lava_active:
			_hazard_pulse_t += delta * 9.0
			var pulse_a: float = 0.28 + 0.16 * (0.5 + 0.5 * sin(_hazard_pulse_t))
			damage_overlay.color = Color(1.0, 0.24, 0.03, maxf(pulse_a, _damage_flash_alpha))
		else:
			damage_overlay.color = Color(0.88, 0.08, 0.08, _damage_flash_alpha)

	_refresh_boss_bar()
	if _card_picker_backdrop != null:
		_card_picker_backdrop.visible = card_picker_panel.visible

	var opt_open: bool = _options_panel != null and _options_panel.visible
	InputDeviceManager.ui_modal_open = card_picker_panel.visible or pause_panel.visible or opt_open or result_panel.visible

	# Menu de pausa (Esc / Xbox Menu quando não está em modo construção)
	var build_active: bool = _match_world != null and _match_world.building_manager != null and _match_world.building_manager.is_build_mode
	if not InputDeviceManager.match_loading and not result_panel.visible and not card_picker_panel.visible and not opt_open and not build_active:
		if Input.is_action_just_pressed("pause"):
			pause_panel.visible = not pause_panel.visible
			if pause_panel.visible:
				_pause_preview_gamepad = InputDeviceManager.is_using_gamepad()
				_refresh_control_prompts()
				_refresh_pause_zoom_label()
				if pause_resume_btn != null:
					pause_resume_btn.grab_focus()

	if pause_panel.visible and _pause_guide_scroll != null and pause_tabs.current_tab == 0 and InputDeviceManager.is_using_gamepad():
		var scroll_axis: float = Input.get_action_strength("fire") - Input.get_action_strength("aim_down_sights")
		_pause_guide_scroll.scroll_vertical += roundi(scroll_axis * delta * 360.0)
	var skip_combo_gamepad: bool = InputDeviceManager.is_using_gamepad() and not Input.is_action_pressed("scoreboard") and (
		(Input.is_action_pressed("equip_slot_1") and Input.is_action_just_pressed("equip_slot_2"))
		or (Input.is_action_pressed("equip_slot_2") and Input.is_action_just_pressed("equip_slot_1"))
	)
	if not InputDeviceManager.match_loading and (Input.is_action_just_pressed("skip_prep") or skip_combo_gamepad) and not card_picker_panel.visible and not pause_panel.visible and not opt_open and not InputDeviceManager.weapon_wheel_open:
		if _current_phase_id == WaveDirector.Phase.PREPARATION or _current_phase_id == WaveDirector.Phase.INTERMISSION:
			_on_skip_prep_pressed()

	if not result_panel.visible and not pause_panel.visible and not opt_open and not InputDeviceManager.weapon_wheel_open:
		var sb_held: bool = Input.is_action_pressed("scoreboard")
		if InputDeviceManager.is_using_gamepad():
			if sb_held:
				if (
					Input.is_action_pressed("structure_slot_1")
					or Input.is_action_pressed("structure_slot_2")
					or Input.is_action_pressed("structure_slot_3")
					or Input.is_action_pressed("structure_slot_4")
					or Input.is_action_pressed("equip_slot_1")
					or Input.is_action_pressed("equip_slot_2")
					or Input.is_action_pressed("aim_down_sights")
					or Input.is_action_pressed("sprint")
					or Input.is_action_pressed("crouch")
				):
					_pad_cam_combo_used = true
			else:
				_pad_cam_combo_used = false
		else:
			_pad_cam_combo_used = false
		scoreboard_panel.visible = sb_held and not _pad_cam_combo_used
		if scoreboard_panel.visible:
			_refresh_tx_log()
	else:
		_pad_cam_combo_used = false
		scoreboard_panel.visible = false

	_refresh_local_player_bars()


func _refresh_local_player_bars() -> void:
	if _match_world == null:
		return
	var p: PlayerSoldier = _match_world.get_local_player()
	if crosshair != null:
		crosshair.set_local_player(p)
	if p == null:
		return

	player_hp_bar.max_value = p.max_health
	player_hp_bar.value = p.health
	player_hp_val.text = "%.0f/%.0f" % [p.health, p.max_health]
	var hp_ratio: float = p.health / maxf(1.0, p.max_health)
	var hp_col: Color = FrontlineTheme.ACCENT_GREEN if hp_ratio > 0.5 else (FrontlineTheme.ACCENT_AMBER if hp_ratio > 0.25 else FrontlineTheme.ACCENT_RED)
	player_hp_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(hp_col, 1))
	player_hp_val.modulate = hp_col

	if p.life_state == PlayerSoldier.LifeState.DOWNED:
		weapon_name_lbl.text = "SOLDADO ABATIDO"
		weapon_name_lbl.modulate = FrontlineTheme.ACCENT_RED
		ammo_val_lbl.text = "%.0fs" % p.downed_timer
	elif p.life_state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
		weapon_name_lbl.text = "MODO ESPECTADOR"
		weapon_name_lbl.modulate = FrontlineTheme.TEXT_MUTED
		ammo_val_lbl.text = "AGUARDANDO"
	else:
		var w_data: WeaponData = p.get_active_weapon_data()
		var w_idx: int = clampi(p.active_weapon_index, 0, WEAPON_ACCENT_COLORS.size() - 1)
		var w_col: Color = WEAPON_ACCENT_COLORS[w_idx]
		var w_base: String = w_data.display_name.to_upper() if w_data != null else "ARMA"
		var tier_tag: String = (" %s" % PlayerSoldier.get_weapon_tier_label(p.weapon_visual_tier)) if p.weapon_visual_tier >= 1 else ""
		weapon_name_lbl.text = "%s%s" % [w_base, tier_tag]
		weapon_name_lbl.modulate = w_col
		if _weapon_role_lbl != null:
			var elem_lbl: String = PlayerSoldier.get_weapon_element_label(p.weapon_element_mode)
			var elem_part: String = (" • %s" % elem_lbl) if not elem_lbl.is_empty() else ""
			_weapon_role_lbl.text = "[%s%s]" % [WEAPON_ROLE_TAGS[w_idx], elem_part]
			_weapon_role_lbl.modulate = w_col
		if _active_weapon_icon != null and w_idx < WEAPON_ICON_IDS.size():
			_active_weapon_icon.set_icon(WEAPON_ICON_IDS[w_idx], Color(0.94, 0.96, 1.0, 0.95), w_col)
		var low_ammo: bool = is_low_ammo(p.ammo_in_mag, p.max_ammo)
		if p.is_reloading:
			ammo_val_lbl.text = "RECARREGANDO"
			ammo_val_lbl.modulate = FrontlineTheme.ACCENT_AMBER
		elif low_ammo:
			var reload_key: String = "[X]" if InputDeviceManager.is_using_gamepad() else "[R]"
			var pulse_ammo: float = 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.012)
			ammo_val_lbl.text = "%d / %d  •  RECARREGAR %s" % [p.ammo_in_mag, p.max_ammo, reload_key]
			ammo_val_lbl.modulate = Color(1.0, 0.30, 0.22, pulse_ammo)
		else:
			ammo_val_lbl.text = "%d / %d" % [p.ammo_in_mag, p.max_ammo]
			ammo_val_lbl.modulate = FrontlineTheme.TEXT_MAIN
		if _ammo_bar != null:
			_ammo_bar.max_value = maxf(1.0, float(p.max_ammo))
			_ammo_bar.value = float(p.ammo_in_mag)
			var bar_col: Color = FrontlineTheme.ACCENT_AMBER if p.is_reloading else (FrontlineTheme.ACCENT_RED if low_ammo else w_col)
			_ammo_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(bar_col))
		_refresh_weapon_slot_strip(w_idx)

	var using_pad: bool = InputDeviceManager.is_using_gamepad()
	if using_pad:
		weapon_chips_lbl.text = "VIEW+LB/RB  Armas   •   VIEW+LT+D-Pad  Arsenal" if Input.is_action_pressed("scoreboard") \
			else "L3  Correr   •   R3  Agachar   •   X  Recarregar"
	var dash_hint: String = "[L3+R3]" if using_pad else "[ALT ESQ.]"
	dash_label.text = "%s DASH" % dash_hint if p.dash_cooldown_left <= 0.05 else ("DASH %.1fs" % p.dash_cooldown_left)
	dash_label.modulate = FrontlineTheme.ACCENT_GREEN if p.dash_cooldown_left <= 0.05 else FrontlineTheme.TEXT_MUTED
	if _stamina_bar != null:
		_stamina_bar.visible = p.life_state == PlayerSoldier.LifeState.ALIVE and p.stamina < PlayerSoldier.MAX_STAMINA - 0.1
		_stamina_bar.value = p.stamina
	if _oxygen_bar != null and _oxygen_lbl != null:
		var show_o2: bool = p.life_state == PlayerSoldier.LifeState.ALIVE and (p.is_submerged or p.oxygen < PlayerSoldier.MAX_OXYGEN - 0.5)
		_oxygen_bar.visible = show_o2
		_oxygen_lbl.visible = show_o2
		if show_o2:
			_oxygen_bar.value = p.oxygen
			var low_o2: bool = p.oxygen < 28.0
			_oxygen_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(FrontlineTheme.ACCENT_RED if low_o2 else Color(0.20, 0.88, 1.0)))
			_oxygen_lbl.text = "O₂ FÔLEGO  %d%%" % roundi(p.oxygen)
			_oxygen_lbl.modulate = FrontlineTheme.ACCENT_RED if low_o2 else Color(0.55, 0.94, 1.0)
	if _underwater_overlay != null and _underwater_mat != null:
		var cam_under: bool = p.is_camera_submerged() and p.life_state == PlayerSoldier.LifeState.ALIVE
		var tgt_u: float = 1.0 if cam_under else 0.0
		_underwater_blend = lerpf(_underwater_blend, tgt_u, 0.22)
		_underwater_overlay.visible = _underwater_blend > 0.01
		_underwater_mat.set_shader_parameter("intensity", _underwater_blend)
		_underwater_mat.set_shader_parameter("oxygen_ratio", clampf(p.oxygen / PlayerSoldier.MAX_OXYGEN, 0.0, 1.0))
	if _marksman_badge_lbl != null:
		var streak: int = p.marksman_streak
		_marksman_badge_lbl.visible = p.life_state == PlayerSoldier.LifeState.ALIVE and streak > 0
		if _marksman_badge_lbl.visible:
			var pct_dmg: int = roundi((p.get_marksman_damage_multiplier() - 1.0) * 100.0)
			var is_max: bool = streak >= PlayerSoldier.MARKSMAN_MAX_STACKS
			var prefix: String = "SOBRECARGA DE PRECISÃO" if is_max else "FOCO DE ATIRADOR"
			_marksman_badge_lbl.text = "%s x%d  (+%d%% DANO • %.1fs)" % [prefix, streak, pct_dmg, p.marksman_timer]
			_marksman_badge_lbl.modulate = Color(0.42, 0.96, 1.0) if is_max else (Color(1.0, 0.85, 0.25) if streak >= 4 else FrontlineTheme.ACCENT_AMBER)

	if _match_world.roguelike_manager != null:
		var my_cards: Array[StringName] = _match_world.roguelike_manager.get_player_cards(p.peer_id)
		cards_count_lbl.text = "CARTAS: %d" % my_cards.size()

	var q_key: String = "[LB]" if using_pad else "[Q]"
	var f_key: String = "[RB]" if using_pad else "[F]"
	_update_equip_card(equip1_card, equip1_lbl, q_key, p.equip_1_cooldown_left, 0, p.get_effective_grenade_element())
	_update_equip_card(equip2_card, equip2_lbl, f_key, p.equip_2_cooldown_left, 1, 0)

	var build_active: bool = _match_world.building_manager != null and _match_world.building_manager.is_build_mode
	var build_slot: int = _match_world.building_manager.selected_slot_index if _match_world.building_manager != null else 0
	_refresh_build_cards(build_active, build_slot)

	if _zoom_badge_lbl != null:
		var lamp_tag: String = " • [L] LUZ ON" if p.flashlight_enabled else " • [L] LUZ"
		if p.is_fps_mode():
			var fps_hint: String = "[VIEW+L3] ISO" if using_pad else ("[F5] ISO • [TAB/CAPS] RODA • [H] SCAN%s" % lamp_tag)
			_zoom_badge_lbl.text = "FPS • FOV %d°  |  %s" % [roundi(p.fps_fov_deg), fps_hint]
		else:
			var z_pct: int = roundi(p.camera_zoom_level * 100.0)
			var cam_deg: int = posmod(roundi(rad_to_deg(p.get_camera_yaw())), 360)
			var cam_hint: String = "[VIEW + L3] FPS  •  [MENU] Comandos" if using_pad else ("[TAB/CAPS] RODA • [H] SCAN%s • [F5] FPS" % lamp_tag)
			_zoom_badge_lbl.text = "%d° • %d%%  |  %s" % [cam_deg, z_pct, cam_hint]
	_refresh_net_telemetry()

	# Prompt contextual de interação / upgrade / sobrecarga / controle manual
	if p.life_state == PlayerSoldier.LifeState.ALIVE and not build_active and not card_picker_panel.visible and not pause_panel.visible:
		var prompt: String = p.get_nearby_context_prompt(_match_world.core_machine, _current_wallet, using_pad)
		context_panel.visible = not prompt.is_empty()
		context_label.text = prompt
		if p.mounted_turret_uid > 0:
			context_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.14, 0.10, 0.03, 0.94), FrontlineTheme.ACCENT_AMBER, 2, 4, 14, 6))
			context_label.modulate = FrontlineTheme.ACCENT_AMBER
		else:
			context_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.06, 0.11, 0.16, 0.92), FrontlineTheme.ACCENT_CYAN, 2, 4, 12, 6))
			context_label.modulate = FrontlineTheme.ACCENT_CYAN
	else:
		context_panel.visible = false


func _update_equip_card(card: PanelContainer, lbl: Label, key_tag: String, cd: float, icon_idx: int = -1, elem_mode: int = 0) -> void:
	var ready: bool = cd <= 0.05
	var e_suffix: String = ""
	if icon_idx == 0 and elem_mode != 0:
		e_suffix = " " + ElementalReactionVFX.get_element_name(elem_mode).left(4)
	lbl.text = ("%s%s" % [key_tag, e_suffix if not e_suffix.is_empty() else " OK"]) if ready else "%s %.1fs" % [key_tag, cd]
	var elem_col: Color = ElementalReactionVFX.get_element_tint(elem_mode) if (icon_idx == 0 and elem_mode != 0) else FrontlineTheme.ACCENT_AMBER
	lbl.modulate = (elem_col if (icon_idx == 0 and elem_mode != 0) else FrontlineTheme.TEXT_MAIN) if ready else FrontlineTheme.TEXT_MUTED
	var border: Color = (Color(elem_col.r, elem_col.g, elem_col.b, 0.85) if (icon_idx == 0 and elem_mode != 0) else Color(0.32, 0.84, 0.96, 0.72)) if ready else Color(0.36, 0.42, 0.48, 0.35)
	card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.04, 0.06, 0.08, 0.72), border, 1, 2, 4, 4))
	if icon_idx >= 0 and icon_idx < _equip_icons.size():
		var eq_id: StringName = &"frag_grenade" if icon_idx == 0 else &"portable_mine"
		var ic_tint: Color = Color(0.92, 0.96, 1.0, 0.94) if ready else Color(0.45, 0.50, 0.56, 0.55)
		var ac_tint: Color = elem_col if (icon_idx == 0 and ready) else (FrontlineTheme.ACCENT_CYAN if ready else Color(0.45, 0.50, 0.56, 0.45))
		_equip_icons[icon_idx].set_icon(eq_id, ic_tint, ac_tint)


func _refresh_build_cards(build_active: bool, selected_slot: int) -> void:
	var pad_tags: Array[String] = ["▲", "►", "▼", "◄"]
	var using_pad: bool = InputDeviceManager.is_using_gamepad()
	var local_pid: int = NetworkManager.get_local_peer_id()
	var bm: BuildingManager = _match_world.building_manager if _match_world != null else null
	if action_hint_lbl != null:
		action_hint_lbl.visible = build_active
	if _turret_cap_lbl != null and bm != null:
		var cnt: Dictionary = bm.get_player_structure_counts(local_pid)
		var t_cur: int = int(cnt.get("turrets", 0))
		var t_max: int = int(cnt.get("max_turrets", 2))
		_turret_cap_lbl.text = "REDE DO CORE: %d / %d TORRES" % [t_cur, t_max]
		_turret_cap_lbl.modulate = FrontlineTheme.ACCENT_RED if t_cur >= t_max else FrontlineTheme.ACCENT_CYAN
		if _turret_cap_sub_lbl != null:
			var next_w: int = bm.get_next_slot_unlock_wave()
			_turret_cap_sub_lbl.text = "Próx. +1 slot na Onda %02d" % next_w if next_w > 0 else "REDE EM CAPACIDADE MÁXIMA"
			_turret_cap_sub_lbl.modulate = FrontlineTheme.ACCENT_AMBER if t_cur >= t_max else FrontlineTheme.TEXT_MUTED

	for i: int in range(build_cards.size()):
		var cost: int = BUILD_COSTS[i]
		if bm != null and i < bm.structure_catalog.size():
			cost = bm.get_effective_build_cost(local_pid, bm.structure_catalog[i])
		var affordable: bool = _current_wallet >= cost
		var is_sel: bool = build_active and selected_slot == i
		var key_tag: String = "[D-%s]" % pad_tags[i] if using_pad else "[%d]" % (i + 5)
		build_labels[i].text = "%s %d" % [key_tag, cost]
		var ic_tint := Color(0.92, 0.96, 1.0, 0.95)
		var ac_tint: Color = FrontlineTheme.ACCENT_CYAN
		if is_sel:
			build_cards[i].add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.18, 0.14, 0.05, 0.92), FrontlineTheme.ACCENT_AMBER, 2, 2, 4, 4))
			build_labels[i].modulate = FrontlineTheme.ACCENT_AMBER
			ic_tint = FrontlineTheme.ACCENT_AMBER
			ac_tint = Color(1.0, 0.88, 0.42)
		elif affordable:
			build_cards[i].add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.04, 0.06, 0.08, 0.72), Color(0.45, 0.54, 0.62, 0.44), 1, 2, 4, 4))
			build_labels[i].modulate = FrontlineTheme.TEXT_MAIN
		else:
			build_cards[i].add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.03, 0.04, 0.06, 0.62), Color(0.24, 0.28, 0.34, 0.35), 1, 2, 4, 4))
			build_labels[i].modulate = FrontlineTheme.TEXT_MUTED
			ic_tint = Color(0.48, 0.54, 0.62, 0.50)
			ac_tint = Color(0.32, 0.52, 0.64, 0.45)
		if i < _build_icons.size() and i < BUILD_ICON_IDS.size():
			_build_icons[i].set_icon(BUILD_ICON_IDS[i], ic_tint, ac_tint)


func _on_core_status_changed(shield: float, max_shield: float, hull: float, max_hull: float, state: int) -> void:
	core_shield_bar.max_value = max_shield
	core_shield_bar.value = shield
	core_shield_val.text = "%.0f/%.0f" % [shield, max_shield]

	core_hull_bar.max_value = max_hull
	core_hull_bar.value = hull
	core_hull_val.text = "%.0f/%.0f" % [hull, max_hull]

	var state_str := "OPERACIONAL"
	var col: Color = FrontlineTheme.ACCENT_GREEN
	match state:
		CoreMachine.CoreState.UNDER_ATTACK:
			state_str = "SOB ATAQUE"
			col = FrontlineTheme.ACCENT_AMBER
		CoreMachine.CoreState.SHIELD_COMPROMISED:
			state_str = "ESCUDO ZERO"
			col = FrontlineTheme.ACCENT_AMBER
		CoreMachine.CoreState.CRITICAL:
			state_str = "CRÍTICO!"
			col = FrontlineTheme.ACCENT_RED
			_show_alert("ALERTA: INTEGRIDADE CRÍTICA DO CORE!", FrontlineTheme.ACCENT_RED, 2.5)
		CoreMachine.CoreState.DESTROYED:
			state_str = "DESTRUÍDO"
			col = FrontlineTheme.ACCENT_RED
	core_state_badge.text = state_str
	core_state_badge.modulate = col
	core_hull_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(col))


func _on_core_under_attack(_pos: Vector3) -> void:
	_show_alert("CORE SOB ATAQUE!", FrontlineTheme.ACCENT_AMBER, 1.8)


func _on_phase_changed(phase_id: int, wave_index: int, active_enemies: int) -> void:
	_current_phase_id = phase_id
	var phase_name := "PREPARAÇÃO"
	var p_col: Color = FrontlineTheme.ACCENT_CYAN
	var show_skip: bool = false
	match phase_id:
		WaveDirector.Phase.PREPARATION:
			phase_name = "PREPARAÇÃO"
			p_col = FrontlineTheme.ACCENT_CYAN
			show_skip = true
		WaveDirector.Phase.WAVE_ACTIVE:
			phase_name = "ONDA EM CURSO"
			p_col = FrontlineTheme.ACCENT_RED
		WaveDirector.Phase.INTERMISSION:
			phase_name = "REORGANIZAÇÃO"
			p_col = FrontlineTheme.ACCENT_GREEN
			show_skip = true
		WaveDirector.Phase.COMPLETED:
			phase_name = "MISSÃO CONCLUÍDA"
			p_col = FrontlineTheme.ACCENT_GREEN
		WaveDirector.Phase.PORTAL_READY:
			phase_name = "PORTAL DE SALTO ABERTO"
			p_col = Color(0.68, 0.42, 1.0)
	var total_waves: int = _match_world.wave_director.get_total_waves() if (_match_world != null and _match_world.wave_director != null) else 10
	var director: WaveDirector = _match_world.wave_director if _match_world != null else null
	var act: int = director.current_act if director != null else 0
	var wave_text: String = "ONDA %02d / %02d" % [wave_index, total_waves]
	if act > 0:
		wave_text = "ATO %s  •  %s" % [WaveDirector.act_roman(act), wave_text]
		if WaveDirector.is_super_horde_wave(wave_index) and phase_id in [WaveDirector.Phase.WAVE_ACTIVE, WaveDirector.Phase.PREPARATION, WaveDirector.Phase.INTERMISSION]:
			phase_name = "SUPER-HORDA  •  " + phase_name
	wave_label.text = wave_text
	phase_label.text = phase_name
	phase_label.modulate = p_col
	enemies_label.text = "AMEAÇAS ATIVAS: %d" % active_enemies
	if skip_prep_btn != null:
		skip_prep_btn.visible = show_skip
		_refresh_ready_prompt()
	if _match_world != null and _match_world.building_manager != null:
		var new_cap: int = _match_world.building_manager.get_max_turrets_for_current_wave(wave_index)
		if wave_index >= 2 and new_cap > _last_known_turret_cap and phase_id == WaveDirector.Phase.INTERMISSION:
			_show_alert("REDE DO CORE EXPANDIDA! CAPACIDADE: %d TORRES (+1 SLOT)" % new_cap, FrontlineTheme.ACCENT_CYAN, 3.2)
		_last_known_turret_cap = new_cap
	refresh_expedition_display()


func refresh_expedition_display() -> void:
	if _match_world == null or _match_world.expedition == null:
		return
	var mission: ExpeditionDirector = _match_world.expedition
	var discovered: bool = mission.has_found_core()
	if discovered and (not core_panel.visible or mission.stage == ExpeditionDirector.Stage.REACTOR_FOUND):
		var core: CoreMachine = _match_world.core_machine
		_on_core_status_changed(core.shield, core.max_shield, core.hull, core.max_hull, core.core_state)
	core_panel.visible = discovered
	if discovered and not mission.can_build():
		core_state_badge.text = "DESLIGADO"
		core_state_badge.modulate = FrontlineTheme.ACCENT_AMBER
	elif discovered and core_state_badge.text == "DESLIGADO":
		core_state_badge.text = "OPERACIONAL"
		core_state_badge.modulate = FrontlineTheme.ACCENT_GREEN
	for card: PanelContainer in build_cards:
		card.visible = mission.can_build()
	timer_label.visible = mission.can_build()
	if mission.can_build():
		return
	skip_prep_btn.hide()
	wave_label.text = "EXPEDIÇÃO  •  SETOR ÍRIS"
	phase_label.modulate = FrontlineTheme.ACCENT_RED if mission.encounter_active else FrontlineTheme.ACCENT_CYAN
	if mission.stage == ExpeditionDirector.Stage.REACTOR_FOUND:
		phase_label.text = "REATOR LOCALIZADO"
		enemies_label.text = "Energize o CORE no terminal"
	elif mission.sector >= ExpeditionDirector.SECTOR_NAMES.size():
		phase_label.text = "CONTENÇÃO LIBERADA"
		enemies_label.text = "Localize a câmara do reator"
	else:
		var name: String = ExpeditionDirector.SECTOR_NAMES[mission.sector]
		phase_label.text = ("%s  •  EM COMBATE" % name if mission.encounter_active else "AVANCE ATÉ %s" % name).to_upper()
		enemies_label.text = "%d ameaças no setor" % mission.threats if mission.encounter_active else "Siga a sinalização do laboratório"


func _on_phase_timer_updated(seconds_left: float) -> void:
	_current_timer_left = maxf(0.0, seconds_left)
	var secs: int = ceili(_current_timer_left)
	if _current_phase_id == WaveDirector.Phase.PREPARATION or _current_phase_id == WaveDirector.Phase.INTERMISSION:
		timer_label.text = "00:%02d" % secs
		timer_label.modulate = FrontlineTheme.ACCENT_AMBER if secs <= 5 else FrontlineTheme.ACCENT_CYAN
	else:
		timer_label.text = "COMBATE"
		timer_label.modulate = FrontlineTheme.ACCENT_RED


func _build_act_banner() -> void:
	_act_banner = PanelContainer.new()
	_act_banner.name = "ActBanner"
	_act_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_act_banner.offset_left = -248.0
	_act_banner.offset_right = 248.0
	_act_banner.offset_top = maxf(alert_panel.offset_bottom, _hazard_banner.offset_bottom) + 12.0
	_act_banner.offset_bottom = _act_banner.offset_top + 58.0
	_act_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_act_banner.hide()
	add_child(_act_banner)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 4)
	_act_banner.add_child(content)
	_act_banner_title = Label.new()
	_act_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_banner_title.add_theme_font_override("font", FrontlineTheme.get_display_font())
	_act_banner_title.add_theme_font_size_override("font_size", 17)
	content.add_child(_act_banner_title)
	_act_banner_subtitle = Label.new()
	_act_banner_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_act_banner_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_act_banner_subtitle.add_theme_font_size_override("font_size", 13)
	_act_banner_subtitle.modulate = Color(0.80, 0.87, 0.92)
	content.add_child(_act_banner_subtitle)


func _on_act_changed(act: int, title: String, subtitle: String) -> void:
	if _act_banner == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _act_tween != null and _act_tween.is_valid():
		_act_tween.kill()
	var tint: Color = FrontlineTheme.ACCENT_CYAN if act == 1 else FrontlineTheme.ACCENT_AMBER
	_act_banner.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.033, 0.054, 0.085, 0.94), tint, 1, 4, 14, 9))
	_act_banner_title.text = "ATO %s  •  %s" % [WaveDirector.act_roman(act), title]
	_act_banner_title.modulate = tint
	_act_banner_subtitle.text = subtitle
	_act_banner.modulate.a = 0.0
	_act_banner.show()
	_act_tween = create_tween()
	_act_tween.tween_property(_act_banner, "modulate:a", 1.0, 0.27).set_trans(Tween.TRANS_SINE)
	_act_tween.tween_interval(2.53)
	_act_tween.tween_property(_act_banner, "modulate:a", 0.0, 0.40).set_trans(Tween.TRANS_SINE)
	_act_tween.tween_callback(_act_banner.hide)


func _on_super_horde_started(wave: int) -> void:
	_show_alert("SUPER-HORDA EM CAMPO" if wave == 9 else "CERCO FINAL • COLOSSO À VISTA", FrontlineTheme.ACCENT_RED, 3.2)


func _on_wave_readiness_changed(_ready_ids: Array[int], _participant_count: int) -> void:
	_refresh_ready_prompt()


func _refresh_ready_prompt() -> void:
	if skip_prep_btn == null:
		return
	var hint: String = "[LB + RB]" if InputDeviceManager.is_using_gamepad() else "[F1 / ENTER]"
	var director: WaveDirector = _match_world.wave_director if _match_world != null else null
	if director == null or (not director.act_structure_enabled() and not director.expedition_defense):
		skip_prep_btn.disabled = false
		skip_prep_btn.text = "%s PRONTO — INICIAR ONDA" % hint
		return
	var count: int = director.ready_peer_ids.size()
	var local_ready: bool = director.ready_peer_ids.has(NetworkManager.get_local_peer_id())
	skip_prep_btn.disabled = local_ready
	skip_prep_btn.text = "PRONTO  %d/%d" % [count, director.ready_player_count] if local_ready else "%s PRONTO  %d/%d" % [hint, count, director.ready_player_count]


func _on_skip_prep_pressed() -> void:
	if _match_world != null and _match_world.wave_director != null and not skip_prep_btn.disabled:
		_match_world.wave_director.request_skip_preparation.rpc_id(1)


func _on_wallet_updated(peer_id: int, new_balance: int, delta: int, _reason: StringName) -> void:
	if peer_id != NetworkManager.get_local_peer_id():
		return
	_current_wallet = new_balance
	scrap_value_lbl.text = "%d" % new_balance
	if delta > 0:
		scrap_delta_lbl.text = "+%d SUCATAS" % delta
		scrap_delta_lbl.modulate = FrontlineTheme.ACCENT_GREEN
		_delta_timer = 1.8
	elif delta < 0:
		scrap_delta_lbl.text = "%d SUCATAS" % delta
		scrap_delta_lbl.modulate = FrontlineTheme.ACCENT_AMBER
		_delta_timer = 1.8


func _on_cards_offered(peer_id: int, card_ids: Array[StringName]) -> void:
	if peer_id != NetworkManager.get_local_peer_id() or card_ids.is_empty():
		return
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	_offered_weapon_drafts.clear()
	_offered_card_ids = card_ids.duplicate()
	var hdr := get_node_or_null("CardPickerPanel/VBox/Header") as Label
	if hdr != null:
		hdr.text = "ARSENAL ROGUELIKE — ESCOLHA 1 DE 3 MELHORIAS"
	_rebuild_card_picker()


func _on_card_selected(peer_id: int, card_id: StringName) -> void:
	if peer_id != NetworkManager.get_local_peer_id():
		return
	_offered_card_ids.clear()
	card_picker_panel.visible = false
	if _match_world != null and _match_world.roguelike_manager != null:
		var c: CardData = _match_world.roguelike_manager.get_card_data(card_id)
		if c != null:
			_show_alert("CARTA EQUIPADA: %s" % c.display_name.to_upper(), FrontlineTheme.ACCENT_AMBER, 2.2)


func _on_weapon_draft_offered(peer_id: int, options: Array) -> void:
	if peer_id != NetworkManager.get_local_peer_id() or options.is_empty():
		return
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	_offered_card_ids.clear()
	_offered_weapon_drafts.clear()
	for opt: Variant in options:
		if opt is Dictionary:
			_offered_weapon_drafts.append(opt as Dictionary)
	_rebuild_weapon_draft_picker()


func _on_weapon_draft_selected(peer_id: int, weapon_idx: int, element_mode: int) -> void:
	if peer_id != NetworkManager.get_local_peer_id():
		return
	_offered_weapon_drafts.clear()
	card_picker_panel.visible = false
	AudioManager.play_sfx(&"loadout_unlock", 0.04)
	var w_name: String = WEAPON_SHORT_NAMES[clampi(weapon_idx, 0, WEAPON_SHORT_NAMES.size() - 1)]
	var e_tag: String = PlayerSoldier.get_weapon_element_label(element_mode)
	_show_alert("ARMA ELEMENTAL EQUIPADA: %s [%s]" % [w_name, e_tag], FPSViewmodelRig.get_element_color(element_mode, weapon_idx), 2.8)


func _pick_weapon_draft(choice_idx: int) -> void:
	if _match_world == null or _match_world.roguelike_manager == null:
		return
	AudioManager.play_sfx(&"ui_click", 0.03)
	_match_world.roguelike_manager.request_pick_weapon_draft.rpc_id(1, choice_idx)


func _rebuild_weapon_draft_picker() -> void:
	if _match_world == null or _match_world.roguelike_manager == null:
		return
	for child: Node in cards_row.get_children():
		child.queue_free()
	_card_buttons.clear()
	var hdr := get_node_or_null("CardPickerPanel/VBox/Header") as Label
	if hdr != null:
		hdr.text = "ARSENAL ELEMENTAL DESBLOQUEADO — ESCOLHA SUA ARMA"
	var disp_f: Font = FrontlineTheme.get_display_font()
	var sub_f: Font = FrontlineTheme.get_subheader_font()

	for i: int in range(_offered_weapon_drafts.size()):
		var opt: Dictionary = _offered_weapon_drafts[i]
		var w_idx: int = clampi(int(opt.get("weapon_idx", 0)), 0, 3)
		var e_mode: int = int(opt.get("element_mode", PlayerSoldier.WEAPON_ELEM_BURN))
		var e_col: Color = FPSViewmodelRig.get_element_color(e_mode, w_idx)

		var card_panel := PanelContainer.new()
		card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.05, 0.08, 0.13, 0.98), e_col, 2, 6, 14, 12))
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		card_panel.add_child(vbox)

		var elem_bar := PanelContainer.new()
		elem_bar.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(e_col.r * 0.24, e_col.g * 0.24, e_col.b * 0.28, 0.96), e_col, 1, 4, 8, 4))
		var badge := Label.new()
		badge.text = "★ ARMA ELEMENTAL  •  %s" % str(opt.get("element_tag", "ELEMENTAL"))
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_font_size_override("font_size", 12)
		if disp_f != null:
			badge.add_theme_font_override("font", disp_f)
		badge.modulate = e_col
		elem_bar.add_child(badge)
		vbox.add_child(elem_bar)

		var icon_center := CenterContainer.new()
		vbox.add_child(icon_center)
		var w_icon := HUDTacticalIcon.new()
		w_icon.custom_minimum_size = Vector2(96, 48)
		w_icon.set_icon(WEAPON_ICON_IDS[w_idx], Color(0.95, 0.97, 1.0, 0.96), e_col)
		var icons := HBoxContainer.new()
		icons.alignment = BoxContainer.ALIGNMENT_CENTER
		icon_center.add_child(icons)
		icons.add_child(w_icon)
		var emblem := CardElementEmblem.new()
		emblem.element = {PlayerSoldier.WEAPON_ELEM_BURN: &"fire", PlayerSoldier.WEAPON_ELEM_SHOCK: &"shock",
			PlayerSoldier.WEAPON_ELEM_CRYO: &"ice"}.get(e_mode, &"")
		emblem.tint = e_col
		emblem.custom_minimum_size = Vector2(66, 64)
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icons.add_child(emblem)

		var title_lbl := Label.new()
		title_lbl.text = str(opt.get("title", "ARMA ELEMENTAL")).to_upper()
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.add_theme_font_size_override("font_size", 17)
		if disp_f != null:
			title_lbl.add_theme_font_override("font", disp_f)
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(title_lbl)

		vbox.add_child(HSeparator.new())

		var desc_lbl := Label.new()
		desc_lbl.text = str(opt.get("summary", ""))
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.add_theme_font_size_override("font_size", 13)
		if sub_f != null:
			desc_lbl.add_theme_font_override("font", sub_f)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.modulate = FrontlineTheme.TEXT_MAIN
		vbox.add_child(desc_lbl)

		var pick_btn := Button.new()
		pick_btn.text = _get_card_button_text(i).replace("CARTA", "ARMA")
		pick_btn.focus_mode = Control.FOCUS_ALL
		if disp_f != null:
			pick_btn.add_theme_font_override("font", disp_f)
		var captured_choice: int = i
		pick_btn.pressed.connect(func() -> void: _pick_weapon_draft(captured_choice))
		vbox.add_child(pick_btn)

		cards_row.add_child(card_panel)
		_card_buttons.append(pick_btn)

	card_picker_panel.visible = not _card_buttons.is_empty()
	if _card_reroll_btn != null:
		_card_reroll_btn.visible = false
	_refresh_control_prompts()
	for bi: int in range(_card_buttons.size()):
		if is_instance_valid(_card_buttons[bi]):
			_card_buttons[bi].text = _get_card_button_text(bi).replace("ESCOLHER CARTA", "EQUIPAR ARMA")
	if not _card_buttons.is_empty():
		_card_buttons[0].grab_focus()


func _build_weapon_hud_enhancements() -> void:
	var soldier_vbox := get_node_or_null("BottomLeftSoldier/VBox") as VBoxContainer
	var w_row := get_node_or_null("BottomLeftSoldier/VBox/WeaponRow") as HBoxContainer
	if soldier_vbox == null:
		return

	_stamina_bar = ProgressBar.new()
	_stamina_bar.name = "StaminaBar"
	_stamina_bar.tooltip_text = "Estamina"
	_stamina_bar.custom_minimum_size.y = 4.0
	_stamina_bar.max_value = PlayerSoldier.MAX_STAMINA
	_stamina_bar.value = PlayerSoldier.MAX_STAMINA
	_stamina_bar.show_percentage = false
	_stamina_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(FrontlineTheme.ACCENT_GREEN))
	_stamina_bar.hide()
	soldier_vbox.add_child(_stamina_bar)
	soldier_vbox.move_child(_stamina_bar, 1)

	_oxygen_lbl = Label.new()
	_oxygen_lbl.name = "OxygenLabel"
	_oxygen_lbl.add_theme_font_size_override("font_size", 10)
	_oxygen_lbl.text = "O₂ FÔLEGO 100%"
	_oxygen_lbl.hide()
	soldier_vbox.add_child(_oxygen_lbl)
	soldier_vbox.move_child(_oxygen_lbl, 2)

	_oxygen_bar = ProgressBar.new()
	_oxygen_bar.name = "OxygenBar"
	_oxygen_bar.tooltip_text = "Oxigênio"
	_oxygen_bar.custom_minimum_size.y = 5.0
	_oxygen_bar.max_value = PlayerSoldier.MAX_OXYGEN
	_oxygen_bar.value = PlayerSoldier.MAX_OXYGEN
	_oxygen_bar.show_percentage = false
	_oxygen_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(Color(0.20, 0.88, 1.0)))
	_oxygen_bar.hide()
	soldier_vbox.add_child(_oxygen_bar)
	soldier_vbox.move_child(_oxygen_bar, 3)

	if _underwater_overlay == null and not DisplayServer.get_name().to_lower().contains("headless"):
		_underwater_overlay = ColorRect.new()
		_underwater_overlay.name = "UnderwaterOverlay"
		_underwater_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_underwater_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_underwater_overlay.color = Color.WHITE
		_underwater_overlay.visible = false
		var u_sh := load("res://assets/shaders/underwater_overlay.gdshader") as Shader
		if u_sh != null:
			_underwater_mat = ShaderMaterial.new()
			_underwater_mat.shader = u_sh
			_underwater_mat.set_shader_parameter("intensity", 0.0)
			_underwater_mat.set_shader_parameter("oxygen_ratio", 1.0)
			_underwater_overlay.material = _underwater_mat
		add_child(_underwater_overlay)
		move_child(_underwater_overlay, 0)

	_marksman_badge_lbl = Label.new()
	_marksman_badge_lbl.name = "MarksmanBadge"
	_marksman_badge_lbl.add_theme_font_size_override("font_size", 10)
	_marksman_badge_lbl.modulate = FrontlineTheme.ACCENT_AMBER
	_marksman_badge_lbl.visible = false
	soldier_vbox.add_child(_marksman_badge_lbl)

	_weapon_role_lbl = Label.new()
	_weapon_role_lbl.text = "[BALÍSTICO]"
	_weapon_role_lbl.add_theme_font_size_override("font_size", 11)
	_weapon_role_lbl.modulate = WEAPON_ACCENT_COLORS[0]
	if w_row != null:
		w_row.get_node("WeaponDetails").add_child(_weapon_role_lbl)

	_ammo_bar = ProgressBar.new()
	_ammo_bar.custom_minimum_size = Vector2(0, 6)
	_ammo_bar.max_value = 30.0
	_ammo_bar.value = 30.0
	_ammo_bar.show_percentage = false
	_ammo_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(WEAPON_ACCENT_COLORS[0]))
	soldier_vbox.add_child(_ammo_bar)
	var ammo_idx: int = (w_row.get_index() + 1) if w_row != null else 2
	soldier_vbox.move_child(_ammo_bar, ammo_idx)

	var slots_row := HBoxContainer.new()
	slots_row.name = "WeaponSlotsRow"
	slots_row.add_theme_constant_override("separation", 5)
	_weapon_slot_cards.clear()
	_weapon_slot_labels.clear()
	var disp_f: Font = FrontlineTheme.get_display_font()
	for i: int in range(WEAPON_SHORT_NAMES.size()):
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lbl := Label.new()
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 11)
		if disp_f != null:
			lbl.add_theme_font_override("font", disp_f)
		card.add_child(lbl)
		slots_row.add_child(card)
		_weapon_slot_cards.append(card)
		_weapon_slot_labels.append(lbl)
	soldier_vbox.add_child(slots_row)
	soldier_vbox.move_child(slots_row, ammo_idx + 1)
	soldier_vbox.move_child(_marksman_badge_lbl, ammo_idx + 2)
	_refresh_weapon_slot_strip(0)


func _refresh_weapon_slot_strip(active_idx: int) -> void:
	var pad: bool = InputDeviceManager.is_using_gamepad()
	var lp: PlayerSoldier = _match_world.get_local_player() if _match_world != null else null
	var unlocked_count: int = lp.get_unlocked_weapon_count() if (lp != null and is_instance_valid(lp)) else 1
	var at_cap: bool = unlocked_count >= PlayerSoldier.MAX_EQUIPPED_WEAPONS
	var progression_on: bool = _match_world != null and _match_world.wave_director != null and _match_world.wave_director.progression_arsenal_enabled
	for i: int in range(_weapon_slot_cards.size()):
		var unlocked: bool = true
		var elem_mode: int = PlayerSoldier.WEAPON_ELEM_NONE
		if lp != null and is_instance_valid(lp):
			unlocked = lp.is_weapon_unlocked(i)
			elem_mode = lp.get_weapon_intrinsic_element(i)
		if i == PlayerSoldier.WEAPON_PISTOL_INDEX:
			_weapon_slot_cards[i].visible = unlocked
			if not unlocked:
				continue
		else:
			_weapon_slot_cards[i].visible = true
		var is_active: bool = unlocked and (i == active_idx)
		var col: Color = FPSViewmodelRig.get_element_color(elem_mode, i) if elem_mode != PlayerSoldier.WEAPON_ELEM_NONE else WEAPON_ACCENT_COLORS[i]
		if is_active:
			_weapon_slot_cards[i].add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(col.r * 0.20, col.g * 0.20, col.b * 0.24, 0.90), col, 1, 2, 4, 2))
			_weapon_slot_labels[i].text = "▶ %s" % WEAPON_SHORT_NAMES[i]
			_weapon_slot_labels[i].modulate = col
		elif unlocked:
			_weapon_slot_cards[i].add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.05, 0.08, 0.13, 0.80), Color(col.r, col.g, col.b, 0.55), 1, 2, 4, 2))
			_weapon_slot_labels[i].text = WEAPON_SHORT_NAMES[i] if pad else ("%d:%s" % [i + 1, WEAPON_SHORT_NAMES[i]])
			_weapon_slot_labels[i].modulate = col if elem_mode != PlayerSoldier.WEAPON_ELEM_NONE else FrontlineTheme.TEXT_MAIN
		elif at_cap or progression_on:
			_weapon_slot_cards[i].add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.02, 0.03, 0.05, 0.45), Color(0.24, 0.28, 0.34, 0.25), 1, 2, 4, 2))
			_weapon_slot_labels[i].text = ("%s EST." if (progression_on and not at_cap) else "%s BLOQ") % WEAPON_SHORT_NAMES[i].left(4)
			_weapon_slot_labels[i].modulate = Color(0.45, 0.50, 0.56, 0.55)
		else:
			_weapon_slot_cards[i].add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.03, 0.04, 0.07, 0.58), Color(0.36, 0.44, 0.54, 0.32), 1, 2, 4, 2))
			var cost_txt: String = "%s (%d)" % [WEAPON_SHORT_NAMES[i].left(4), PlayerSoldier.SECONDARY_WEAPON_COST]
			_weapon_slot_labels[i].text = cost_txt if pad else ("%d:%s" % [i + 1, cost_txt])
			_weapon_slot_labels[i].modulate = FrontlineTheme.ACCENT_AMBER * Color(1.0, 1.0, 1.0, 0.80)


func _on_loadout_feedback(peer_id: int, success: bool, msg: String) -> void:
	if peer_id != NetworkManager.get_local_peer_id():
		return
	_show_alert(msg, FrontlineTheme.ACCENT_GREEN if success else FrontlineTheme.ACCENT_AMBER, 2.4)


func _apply_mockup_m5_layout() -> void:
	var bg_smoked := Color(0.03, 0.04, 0.06, 0.68)
	var border_steel := Color(0.45, 0.54, 0.62, 0.44)
	var disp_f: Font = FrontlineTheme.get_display_font()

	core_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(bg_smoked, border_steel, 1, 2, 10, 7))
	wave_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(bg_smoked, Color(0.95, 0.72, 0.14, 0.45), 1, 2, 10, 5))

	# 3. TOPO DIREITO: Radar circular grande sem caixa retangular (estilo mockup)
	if radar_panel != null:
		radar_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		radar_panel.offset_left = -222.0
		radar_panel.offset_top = 10.0
		radar_panel.offset_right = -14.0
		radar_panel.offset_bottom = 266.0
	if minimap != null:
		minimap.custom_minimum_size = Vector2(202, 202)
	if radar_hint_lbl != null:
		radar_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		radar_hint_lbl.add_theme_font_size_override("font_size", 12)
		if disp_f != null:
			radar_hint_lbl.add_theme_font_override("font", disp_f)
	if _zoom_badge_lbl != null:
		_zoom_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_zoom_badge_lbl.add_theme_font_size_override("font_size", 10)
		_zoom_badge_lbl.modulate = Color(0.68, 0.78, 0.86, 0.88)
	if _net_telemetry_lbl != null:
		_net_telemetry_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_net_telemetry_lbl.add_theme_font_size_override("font_size", 10)
		_net_telemetry_lbl.modulate = FrontlineTheme.ACCENT_CYAN

	# 4. INFERIOR ESQUERDO: Card RIFLE compacto com silhueta vetorial e 4 slots
	var soldier_vbox := get_node_or_null("BottomLeftSoldier/VBox") as VBoxContainer
	if soldier_panel != null:
		soldier_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(bg_smoked, Color(0.95, 0.72, 0.14, 0.50), 1, 2, 10, 7))
	if soldier_vbox != null:
		soldier_vbox.add_theme_constant_override("separation", 4)
		var w_row := soldier_vbox.get_node_or_null("WeaponRow") as HBoxContainer
		if w_row != null and _active_weapon_icon == null:
			var main_hb := HBoxContainer.new()
			main_hb.name = "WeaponMainRow"
			main_hb.add_theme_constant_override("separation", 8)
			soldier_vbox.add_child(main_hb)
			soldier_vbox.move_child(main_hb, w_row.get_index())
			_active_weapon_icon = HUDTacticalIcon.new()
			_active_weapon_icon.custom_minimum_size = Vector2(72, 32)
			_active_weapon_icon.set_icon(&"assault", Color(0.94, 0.96, 1.0, 0.95), WEAPON_ACCENT_COLORS[0])
			main_hb.add_child(_active_weapon_icon)
			w_row.reparent(main_hb, false)
			w_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if _ammo_bar != null:
			_ammo_bar.custom_minimum_size = Vector2(0, 4)

	# 5. INFERIOR DIREITO: Libera centro inferior e monta dock compacto com ícones vetoriais
	if dock_panel != null:
		dock_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		dock_panel.anchor_left = 1.0
		dock_panel.anchor_right = 1.0
		dock_panel.anchor_top = 1.0
		dock_panel.anchor_bottom = 1.0
		dock_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		dock_panel.offset_left = -454.0
		dock_panel.offset_top = -84.0
		dock_panel.offset_right = -16.0
		dock_panel.offset_bottom = -14.0
	var sep_node := get_node_or_null("BottomCenterDock/VBox/SlotsRow/Sep") as Control
	if sep_node != null:
		sep_node.visible = false
	if action_hint_lbl != null:
		action_hint_lbl.visible = false

	_equip_icons.clear()
	var card_specs: Array[Dictionary] = [
		{"card": equip1_card, "lbl": equip1_lbl, "icon": &"frag_grenade", "is_equip": true},
		{"card": equip2_card, "lbl": equip2_lbl, "icon": &"portable_mine", "is_equip": true},
		{"card": build_cards[0], "lbl": build_labels[0], "icon": &"auto_turret", "is_equip": false},
		{"card": build_cards[1], "lbl": build_labels[1], "icon": &"cannon_turret", "is_equip": false},
		{"card": build_cards[2], "lbl": build_labels[2], "icon": &"freeze_turret", "is_equip": false},
		{"card": build_cards[3], "lbl": build_labels[3], "icon": &"defense_barrier", "is_equip": false},
	]
	_build_icons.clear()
	for spec: Dictionary in card_specs:
		var card_n := spec["card"] as PanelContainer
		var lbl_n := spec["lbl"] as Label
		if card_n == null or lbl_n == null:
			continue
		card_n.custom_minimum_size = Vector2(68, 66)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 2)
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		card_n.add_child(vb)
		var ic := HUDTacticalIcon.new()
		ic.custom_minimum_size = Vector2(40, 30)
		ic.set_icon(spec["icon"] as StringName, Color(0.92, 0.96, 1.0, 0.95), FrontlineTheme.ACCENT_CYAN)
		vb.add_child(ic)
		lbl_n.reparent(vb, false)
		lbl_n.add_theme_font_size_override("font_size", 10)
		lbl_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if bool(spec["is_equip"]):
			_equip_icons.append(ic)
		else:
			_build_icons.append(ic)

	# 6. CARTEIRA + REDE DO CORE COMPACTA ACIMA DOS ÍCONES (INFERIOR DIREITO)
	if wallet_panel != null:
		wallet_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(bg_smoked, Color(0.95, 0.72, 0.14, 0.65), 1, 2, 10, 4))
		wallet_panel.offset_left = -316.0
		wallet_panel.offset_top = -134.0
		wallet_panel.offset_right = -16.0
		wallet_panel.offset_bottom = -88.0
		var w_title := wallet_panel.get_node_or_null("VBox/Title") as Label
		if w_title != null:
			w_title.visible = false
		var w_vbox := wallet_panel.get_node_or_null("VBox") as VBoxContainer
		if w_vbox != null:
			w_vbox.add_theme_constant_override("separation", 1)
			var scrap_row := HBoxContainer.new()
			scrap_row.add_theme_constant_override("separation", 8)
			scrap_row.alignment = BoxContainer.ALIGNMENT_END
			w_vbox.add_child(scrap_row)
			w_vbox.move_child(scrap_row, 0)
			if scrap_delta_lbl != null:
				scrap_delta_lbl.reparent(scrap_row, false)
				scrap_delta_lbl.add_theme_font_size_override("font_size", 10)
			if scrap_value_lbl != null:
				scrap_value_lbl.reparent(scrap_row, false)
				scrap_value_lbl.add_theme_font_size_override("font_size", 18)
		if _turret_cap_lbl != null:
			_turret_cap_lbl.add_theme_font_size_override("font_size", 11)
		if _turret_cap_sub_lbl != null:
			_turret_cap_sub_lbl.visible = false

	# 7. PROMPT CONTEXTUAL NO CENTRO INFERIOR AGORA LIVRE
	if context_panel != null:
		context_panel.offset_left = -250.0
		context_panel.offset_top = -54.0
		context_panel.offset_right = 250.0
		context_panel.offset_bottom = -18.0


func _build_card_picker_backdrop() -> void:
	if _card_picker_backdrop != null or card_picker_panel == null:
		return
	_card_picker_backdrop = ColorRect.new()
	_card_picker_backdrop.name = "CardPickerBackdrop"
	_card_picker_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card_picker_backdrop.color = Color(0.02, 0.03, 0.06, 0.72)
	_card_picker_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_card_picker_backdrop.visible = false
	add_child(_card_picker_backdrop)
	move_child(_card_picker_backdrop, card_picker_panel.get_index())


func _rebuild_card_picker() -> void:
	if _match_world == null or _match_world.roguelike_manager == null:
		return
	for child: Node in cards_row.get_children():
		child.queue_free()
	_card_buttons.clear()

	var disp_f: Font = FrontlineTheme.get_display_font()
	var sub_f: Font = FrontlineTheme.get_subheader_font()

	for i: int in range(_offered_card_ids.size()):
		var cid: StringName = _offered_card_ids[i]
		var c_data: CardData = _match_world.roguelike_manager.get_card_data(cid)
		if c_data == null:
			continue

		var card_panel := PanelContainer.new()
		card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rarity_col: Color = _get_rarity_color(c_data.rarity)
		var element: StringName = _get_card_element(c_data)
		var accent: Color = {&"fire": Color("ff894f"), &"shock": Color("ffe07d"), &"ice": Color("7de9ff")}.get(element, rarity_col)
		var card_tint: Color = Color(0.038, 0.056, 0.082).lerp(accent, 0.09)
		card_panel.add_theme_stylebox_override(
			"panel",
			FrontlineTheme.make_panel_style(card_tint, rarity_col, 2, 8, 14, 12)
		)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 8)
		card_panel.add_child(vbox)

		# 1. Faixa de Raridade superior
		var rarity_bar := PanelContainer.new()
		rarity_bar.add_theme_stylebox_override(
			"panel",
			FrontlineTheme.make_panel_style(Color(rarity_col.r * 0.22, rarity_col.g * 0.22, rarity_col.b * 0.26, 0.96), rarity_col, 1, 4, 8, 4)
		)
		var badge_lbl := Label.new()
		var cat_label: String = _get_category_name(c_data.category)
		if c_data.weapon_filter >= 0 and c_data.weapon_filter < WEAPON_SHORT_NAMES.size():
			cat_label = "★ %s" % WEAPON_SHORT_NAMES[c_data.weapon_filter]
		badge_lbl.text = "%s  •  %s" % [cat_label, _get_rarity_name(c_data.rarity)]
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.add_theme_font_size_override("font_size", 12)
		if disp_f != null:
			badge_lbl.add_theme_font_override("font", disp_f)
		badge_lbl.modulate = rarity_col
		rarity_bar.add_child(badge_lbl)
		vbox.add_child(rarity_bar)

		# 2. Emblema tático visual central da categoria
		var emblem_center := CenterContainer.new()
		vbox.add_child(emblem_center)
		var emblem_box := PanelContainer.new()
		emblem_box.custom_minimum_size = Vector2(140, 64)
		emblem_box.add_theme_stylebox_override(
			"panel",
			FrontlineTheme.make_panel_style(Color(0.025, 0.038, 0.055).lerp(accent, 0.13), Color(accent, 0.64), 1, 7, 8, 3)
		)
		var emblem_content := VBoxContainer.new()
		emblem_content.add_theme_constant_override("separation", 0)
		emblem_box.add_child(emblem_content)
		if not element.is_empty():
			var artwork := CardElementEmblem.new()
			artwork.element = element
			artwork.tint = accent
			artwork.custom_minimum_size.y = 63
			artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
			emblem_content.add_child(artwork)
		var emblem_lbl := Label.new()
		emblem_lbl.text = {&"fire": "FOGO", &"shock": "RAIO", &"ice": "GELO"}.get(element, _get_category_emblem(c_data))
		emblem_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		emblem_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		emblem_lbl.add_theme_font_size_override("font_size", 13 if not element.is_empty() else 20)
		if disp_f != null:
			emblem_lbl.add_theme_font_override("font", disp_f)
		emblem_lbl.modulate = accent
		emblem_content.add_child(emblem_lbl)
		emblem_center.add_child(emblem_box)

		# 3. Título da Carta
		var title_lbl := Label.new()
		title_lbl.text = c_data.display_name.to_upper()
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title_lbl.add_theme_font_size_override("font_size", 18)
		if disp_f != null:
			title_lbl.add_theme_font_override("font", disp_f)
		title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(title_lbl)

		var hsep := HSeparator.new()
		vbox.add_child(hsep)

		# 4. Pílulas de Atributos (Stat Chips)
		var pills_box := HFlowContainer.new()
		pills_box.alignment = FlowContainer.ALIGNMENT_CENTER
		pills_box.add_theme_constant_override("h_separation", 6)
		pills_box.add_theme_constant_override("v_separation", 4)
		for pill_txt: String in _build_card_stat_pills(c_data):
			var pill := PanelContainer.new()
			pill.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.09, 0.15, 0.22, 0.95), rarity_col * Color(1, 1, 1, 0.55), 1, 4, 8, 3))
			var pl := Label.new()
			pl.text = pill_txt
			pl.add_theme_font_size_override("font_size", 11)
			if sub_f != null:
				pl.add_theme_font_override("font", sub_f)
			pl.modulate = rarity_col
			pill.add_child(pl)
			pills_box.add_child(pill)
		vbox.add_child(pills_box)

		# 5. Descrição completa
		var desc_lbl := Label.new()
		desc_lbl.text = c_data.description
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_lbl.modulate = FrontlineTheme.TEXT_MAIN
		vbox.add_child(desc_lbl)

		if not c_data.synergy_tags.is_empty():
			var tags_lbl := Label.new()
			var tag_strs: PackedStringArray = []
			for t: StringName in c_data.synergy_tags:
				tag_strs.append("#%s" % str(t))
			tags_lbl.text = "Sinergia: %s" % " ".join(tag_strs)
			tags_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tags_lbl.add_theme_font_size_override("font_size", 11)
			tags_lbl.modulate = FrontlineTheme.ACCENT_CYAN
			vbox.add_child(tags_lbl)

		var pick_btn := Button.new()
		pick_btn.text = _get_card_button_text(i)
		pick_btn.focus_mode = Control.FOCUS_ALL
		if disp_f != null:
			pick_btn.add_theme_font_override("font", disp_f)
		var captured_id: StringName = cid
		pick_btn.pressed.connect(func() -> void: _pick_card(captured_id))
		vbox.add_child(pick_btn)

		cards_row.add_child(card_panel)
		_card_buttons.append(pick_btn)

	card_picker_panel.visible = not _card_buttons.is_empty()
	_refresh_card_reroll_button()
	_refresh_control_prompts()
	if not _card_buttons.is_empty():
		_card_buttons[0].grab_focus()


func _get_card_element(c_data: CardData) -> StringName:
	for m: StatModifierData in c_data.modifiers:
		if m == null:
			continue
		if m.granted_tags.has(&"element_ice"):
			return &"ice"
		if m.granted_tags.has(&"element_fire"):
			return &"fire"
		if m.granted_tags.has(&"element_electric") or m.granted_tags.has(&"element_shock"):
			return &"shock"
	return &""


func _get_category_emblem(c_data: CardData) -> String:
	match c_data.category:
		CardData.CardCategory.WEAPON:
			return "⚔ ARMA"
		CardData.CardCategory.TURRET:
			return "◈ TORRE"
		CardData.CardCategory.CHARACTER:
			return "⛨ SOLO"
		CardData.CardCategory.TEAM:
			return "✦ EQUIPE"
		CardData.CardCategory.LEGENDARY:
			return "★ LENDA"
		_:
			return "◆ MOD"


func _build_card_stat_pills(c_data: CardData) -> Array[String]:
	var pills: Array[String] = []
	for m: StatModifierData in c_data.modifiers:
		if m == null:
			continue
		var pct: int = roundi(m.value * 100.0)
		var sign_s: String = "+" if m.value >= 0.0 else ""
		var stat_n: String = str(m.stat_key)
		if stat_n == "damage_mult":
			pills.append("%s%d%% DANO" % [sign_s, pct])
		elif stat_n == "fire_rate_mult":
			pills.append("%s%d%% CADÊNCIA" % [sign_s, pct])
		elif stat_n == "range_mult":
			pills.append("%s%d%% ALCANCE" % [sign_s, pct])
		elif stat_n == "pierce_count":
			pills.append("+%d PERFURAÇÃO" % roundi(m.value))
		elif stat_n == "reload_speed_mult":
			pills.append("%s%d%% RECARGA" % [sign_s, pct])
		elif stat_n == "mag_size_mult":
			pills.append("%s%d%% PENTE" % [sign_s, pct])
		elif stat_n == "aoe_radius_mult":
			pills.append("%s%d%% RAIO AoE" % [sign_s, pct])
		elif stat_n == "crit_mult":
			pills.append("%s%d%% CRÍTICO" % [sign_s, pct])
		elif stat_n == "recoil_mult":
			pills.append("%s%d%% RECUO" % [sign_s, pct])
		elif stat_n == "move_speed_mult":
			pills.append("%s%d%% VELOC." % [sign_s, pct])
		elif stat_n == "dash_cd_mult":
			pills.append("%s%d%% CD DASH" % [sign_s, pct])
		elif stat_n == "max_hp_flat":
			pills.append("+%d HP" % roundi(m.value))
		elif stat_n == "max_shield_flat":
			if m.operation == StatModifierData.Operation.ADD_PERCENT:
				pills.append("%s%d%% ESCUDO" % [sign_s, pct])
			else:
				pills.append("%s%d ESCUDO" % [sign_s, roundi(m.value)])
		elif stat_n == "shield_regen_mult":
			pills.append("%s%d%% REGEN ESC." % [sign_s, pct])
		elif stat_n == "overload_cd_mult":
			pills.append("%s%d%% CD SOBRECARGA" % [sign_s, pct])
		else:
			pills.append("%s%d%% %s" % [sign_s, pct, stat_n.to_upper()])
		for tag: StringName in m.granted_tags:
			if tag == &"burn_on_hit":
				pills.append("QUEIMADURA")
			elif tag == &"shock_on_hit":
				pills.append("CHOQUE")
			elif tag == &"slow_on_hit":
				pills.append("CONGELA")
			elif tag == &"synergy_thermal_shock":
				pills.append("CHOQUE TÉRMICO")
			elif tag == &"synergy_arc_overload":
				pills.append("ARCO VOLTAICO")
	if pills.size() > 4:
		pills.resize(4)
	return pills


func _get_card_button_text(idx: int) -> String:
	if InputDeviceManager.is_using_gamepad():
		var xbox_tags: Array[String] = ["[X]", "[Y]", "[B]"]
		var tag: String = xbox_tags[idx] if idx < xbox_tags.size() else "[A]"
		return "%s ESCOLHER CARTA" % tag
	return "[%d] ESCOLHER CARTA" % (idx + 1)


func _pick_card(card_id: StringName) -> void:
	if _match_world == null or _match_world.roguelike_manager == null:
		return
	_match_world.roguelike_manager.request_pick_card.rpc_id(1, String(card_id))
	card_picker_panel.visible = false


func _refresh_card_reroll_button() -> void:
	var picker_vbox := get_node_or_null("CardPickerPanel/VBox") as VBoxContainer
	if picker_vbox == null or _match_world == null or _match_world.roguelike_manager == null:
		return
	if _card_reroll_btn == null:
		_card_reroll_btn = Button.new()
		_card_reroll_btn.name = "CardRerollButton"
		_card_reroll_btn.custom_minimum_size = Vector2(280, 34)
		_card_reroll_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var disp_f: Font = FrontlineTheme.get_display_font()
		if disp_f != null:
			_card_reroll_btn.add_theme_font_override("font", disp_f)
		_card_reroll_btn.pressed.connect(_request_card_reroll)
		picker_vbox.add_child(_card_reroll_btn)
	var local_id: int = NetworkManager.get_local_peer_id()
	var cost: int = _match_world.roguelike_manager.get_reroll_cost(local_id)
	var can_pay: bool = _current_wallet >= cost
	var key_lbl: String = "[LB]" if InputDeviceManager.is_using_gamepad() else "[R]"
	_card_reroll_btn.text = "%s NOVAS CARTAS (%d SUC.)" % [key_lbl, cost]
	_card_reroll_btn.disabled = not can_pay
	_card_reroll_btn.modulate = FrontlineTheme.ACCENT_AMBER if can_pay else FrontlineTheme.TEXT_MUTED


func _request_card_reroll() -> void:
	if not card_picker_panel.visible or _match_world == null or _match_world.roguelike_manager == null:
		return
	var local_id: int = NetworkManager.get_local_peer_id()
	var cost: int = _match_world.roguelike_manager.get_reroll_cost(local_id)
	if _current_wallet < cost:
		_show_alert("SUCATA INSUFICIENTE PARA REROLL (%d SUC.)" % cost, FrontlineTheme.ACCENT_AMBER, 1.8)
		return
	AudioManager.play_sfx(&"ui_click", 0.04)
	_match_world.roguelike_manager.request_reroll_offer.rpc_id(1)


func _on_scoreboard_updated(entries: Array[Dictionary]) -> void:
	_latest_scoreboard = entries
	for child: Node in scoreboard_list.get_children():
		child.queue_free()

	for i: int in range(entries.size()):
		var e: Dictionary = entries[i]
		var row := PanelContainer.new()
		var is_leader: bool = (i == 0)
		row.add_theme_stylebox_override(
			"panel",
			FrontlineTheme.make_panel_style(
				Color(0.14, 0.12, 0.05, 0.92) if is_leader else FrontlineTheme.BG_SLOT,
				FrontlineTheme.ACCENT_AMBER if is_leader else FrontlineTheme.BORDER_SUBTLE,
				1,
				3,
				10,
				6
			)
		)
		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 2)
		row.add_child(vbox)

		var lbl := Label.new()
		var leader_tag: String = "[LÍDER] " if is_leader else "        "
		var peer_id: int = int(e.get("peer_id", 1))
		var ping_part: String = ""
		if NetworkManager.is_network_session_active:
			if peer_id == 1:
				ping_part = "  |  HOST 0 ms"
			else:
				var peer_ping: int = NetworkManager.get_peer_ping_ms(peer_id)
				ping_part = "  |  PING: %d ms" % peer_ping if peer_ping >= 0 else "  |  PING: --"
		lbl.text = "%s%s  |  PTS: %d  |  ABATES: %d  |  ASSIST: %d  |  DANO: %.0f  |  DEF: %d  |  CONSTR: %d  |  REPARO: %d%s" % [
			leader_tag,
			str(e.get("name", "Soldado")),
			int(e.get("score", 0)),
			int(e.get("kills", 0)),
			int(e.get("assists", 0)),
			float(e.get("damage_dealt", 0.0)),
			int(e.get("defensive_contribution", 0)),
			int(e.get("structures_built", 0)),
			int(e.get("structures_repaired", 0)),
			ping_part,
		]
		var c_idx: int = int(e.get("color_index", 0))
		lbl.modulate = PlayerSoldier.PLAYER_COLORS[posmod(c_idx, PlayerSoldier.PLAYER_COLORS.size())]
		vbox.add_child(lbl)

		var cards_arr: Array = e.get("cards", [])
		var cards_lbl := Label.new()
		cards_lbl.add_theme_font_size_override("font_size", 11)
		cards_lbl.modulate = FrontlineTheme.ACCENT_CYAN if not cards_arr.is_empty() else FrontlineTheme.TEXT_MUTED
		cards_lbl.text = "    Cartas (%d): %s" % [cards_arr.size(), ", ".join(PackedStringArray(cards_arr)) if not cards_arr.is_empty() else "Nenhuma selecionada ainda"]
		vbox.add_child(cards_lbl)

		scoreboard_list.add_child(row)

	if scoreboard_panel.visible:
		_refresh_tx_log()


static func is_low_ammo(ammo_in_mag: int, max_ammo: int) -> bool:
	return max_ammo > 0 and (ammo_in_mag <= 0 or float(ammo_in_mag) / float(max_ammo) <= 0.25)


func _refresh_net_telemetry() -> void:
	if _net_telemetry_lbl == null:
		return
	var tel_on: bool = SaveManager.is_perf_telemetry_enabled()
	_net_telemetry_lbl.visible = tel_on
	if not tel_on:
		return
	var fps: int = Engine.get_frames_per_second()
	if NetworkManager.is_network_session_active:
		if NetworkManager.is_host():
			_net_telemetry_lbl.text = "%d FPS  •  HOST (0 ms)" % fps
			_net_telemetry_lbl.modulate = NetworkManager.get_ping_quality_color(0)
		else:
			var ping_ms: int = NetworkManager.get_local_ping_ms()
			var q_lbl: String = NetworkManager.get_ping_quality_label(ping_ms)
			var ping_str: String = "%d ms" % ping_ms if ping_ms >= 0 else "-- ms"
			var jit_str: String = " ±%d" % NetworkManager.local_jitter_ms if NetworkManager.local_jitter_ms > 0 else ""
			_net_telemetry_lbl.text = "%d FPS  •  PING %s%s (%s)" % [fps, ping_str, jit_str, q_lbl]
			_net_telemetry_lbl.modulate = NetworkManager.get_ping_quality_color(ping_ms)
	else:
		_net_telemetry_lbl.text = "%d FPS  •  SOLO OFFLINE" % fps
		_net_telemetry_lbl.modulate = FrontlineTheme.ACCENT_CYAN


func _refresh_tx_log() -> void:
	if tx_log_lbl == null or _match_world == null or _match_world.economy_manager == null:
		return
	var txs: Array[Dictionary] = _match_world.economy_manager.get_recent_transactions_for_peer(NetworkManager.get_local_peer_id(), 5)
	if txs.is_empty():
		tx_log_lbl.text = "Sem movimentações recentes."
		return
	var parts: PackedStringArray = []
	for tx: Dictionary in txs:
		var d: int = int(tx.get("delta", 0))
		var sign_str: String = "+%d" % d if d >= 0 else "%d" % d
		parts.append("%s (%s)" % [sign_str, str(tx.get("reason", ""))])
	tx_log_lbl.text = " | ".join(parts)


func _on_structure_event(event_type: StringName, _pos: Vector3, owner_peer_id: int) -> void:
	if event_type == &"built" and owner_peer_id == NetworkManager.get_local_peer_id():
		_show_alert("ESTRUTURA DEFENSIVA IMPLANTADA!", FrontlineTheme.ACCENT_GREEN, 1.5)
	elif event_type == &"upgraded" and owner_peer_id == NetworkManager.get_local_peer_id():
		_show_alert("ESTRUTURA EVOLUÍDA!", FrontlineTheme.ACCENT_AMBER, 1.6)
	elif event_type == &"destroyed":
		_show_alert("ESTRUTURA DEFENSIVA DESTRUÍDA!", FrontlineTheme.ACCENT_RED, 1.8)


func _on_build_feedback(success: bool, reason: StringName) -> void:
	if success:
		return
	var msg: String = "AÇÃO BLOQUEADA: %s" % str(reason).to_upper()
	match reason:
		&"expedition_core_offline":
			msg = "ENERGIZE O CORE PARA MONTAR DEFESAS."
		&"woods_build_area":
			msg = "MONTE AS DEFESAS NA ÁREA DO BUNKER."
		&"expedition_build_area":
			msg = "MONTE AS DEFESAS DENTRO DA CÂMARA DO REATOR."
		&"turret_limit_reached":
			msg = "REDE DO CORE LOTADA! Avance ondas ou desmonte uma torreta."
		&"barrier_limit_reached":
			msg = "LIMITE DE BARREIRAS ATINGIDO (MÁX. 3 POR JOGADOR)."
		&"insufficient_scrap":
			msg = "SUCATAS INSUFICIENTES PARA ESTA OPERAÇÃO."
		&"overlap":
			msg = "ESPAÇO OCUPADO! Mova para uma área ou base livre."
		&"blocks_all_paths":
			msg = "POSIÇÃO BLOQUEIA ROTA! Mantenha ao menos 1 acesso ao CORE."
		&"too_close_to_core":
			msg = "MUITO PERTO DO CORE! Afaste para construir."
		&"too_close_to_spawn":
			msg = "MUITO PERTO DO PORTAL INIMIGO!"
		&"turret_occupied":
			msg = "ESTA TORRETA JÁ ESTÁ SENDO OPERADA POR OUTRO ALIADO."
		&"no_controllable_turret":
			msg = "NENHUMA TORRETA CONTROLÁVEL PRÓXIMA."
	_show_alert(msg, FrontlineTheme.ACCENT_RED, 2.4)


func _on_build_mode_changed(active: bool, structure_data: StructureData) -> void:
	if active and structure_data != null:
		var confirm_hint: String = "[A] CONFIRMA | [B] CANCELA" if InputDeviceManager.is_using_gamepad() else "[LMB] CONFIRMA | [RMB] CANCELA"
		_show_alert("CONSTRUIR: %s (%d SUCATAS) — %s" % [structure_data.display_name.to_upper(), structure_data.scrap_cost, confirm_hint], FrontlineTheme.ACCENT_AMBER, 2.6)


func _on_player_life_state_changed(peer_id: int, state: int, _timer: float) -> void:
	if peer_id != NetworkManager.get_local_peer_id():
		return
	if state == PlayerSoldier.LifeState.DOWNED:
		_show_alert("SOLDADO ABATIDO! AGUARDANDO RESGATE DE ALIADO...", FrontlineTheme.ACCENT_RED, 2.5)
	elif state == PlayerSoldier.LifeState.DEAD_WAITING_ROUND:
		_show_alert("BAIXA CONFIRMADA — AGUARDANDO PRÓXIMO ROUND", FrontlineTheme.ACCENT_RED, 3.5)


func _on_match_ended(victory: bool, reason: StringName, final_scoreboard: Array[Dictionary]) -> void:
	result_panel.visible = true
	scoreboard_panel.visible = false
	card_picker_panel.visible = false
	pause_panel.visible = false
	result_title.text = "MISSÃO CUMPRIDA — VITÓRIA!" if victory else "MISSÃO FRACASSADA — DERROTA"
	result_title.modulate = FrontlineTheme.ACCENT_GREEN if victory else FrontlineTheme.ACCENT_RED

	var lines: PackedStringArray = ["Relatório: %s" % str(reason).to_upper(), ""]
	var board: Array[Dictionary] = final_scoreboard if not final_scoreboard.is_empty() else _latest_scoreboard
	for i: int in range(board.size()):
		var e: Dictionary = board[i]
		var cards_arr: Array = e.get("cards", [])
		var cards_txt: String = ", ".join(PackedStringArray(cards_arr)) if not cards_arr.is_empty() else "Nenhuma"
		lines.append("%dº  %s  —  %d pts  |  Abates: %d  |  Assist: %d  |  Dano: %.0f  |  Reparos: %d" % [
			i + 1,
			str(e.get("name", "Soldado")),
			int(e.get("score", 0)),
			int(e.get("kills", 0)),
			int(e.get("assists", 0)),
			float(e.get("damage_dealt", 0.0)),
			int(e.get("structures_repaired", 0)),
		])
		lines.append("      Cartas: %s" % cards_txt)

	if not DisplayServer.get_name().to_lower().contains("headless"):
		var local_pid: int = NetworkManager.get_local_peer_id()
		var local_entry: Dictionary = {}
		for item: Dictionary in board:
			if int(item.get("peer_id", 0)) == local_pid:
				local_entry = item
				break
		var meta: Dictionary = SaveManager.record_match_result(victory, local_entry)
		var rank_banner: String = "  |  PROMOVIDO!" if bool(meta.get("rank_up", false)) else ""
		lines.append("")
		lines.append("PROGRESSÃO: +%d XP  |  Patente: %s (Nv %d • %d XP)%s" % [
			int(meta.get("xp_gained", 0)),
			str(meta.get("rank_title", "Recruta")),
			int(meta.get("new_rank", 1)),
			int(meta.get("total_xp", 0)),
			rank_banner,
		])

	result_summary.text = "\n".join(lines)


func _on_input_mode_changed(_mode: InputDeviceManager.InputMode) -> void:
	_refresh_control_prompts()


func _on_fullscreen_changed(is_fs: bool) -> void:
	if pause_fullscreen_btn != null:
		if InputDeviceManager.is_using_gamepad():
			pause_fullscreen_btn.text = "MODO JANELA" if is_fs else "TELA CHEIA"
		else:
			pause_fullscreen_btn.text = "MODO JANELA (F11)" if is_fs else "TELA CHEIA (F11)"


func _on_boss_warning(_boss_id: StringName) -> void:
	_show_alert("ALERTA CRÍTICO: COLOSSO DE CERCO APROXIMANDO-SE!", FrontlineTheme.ACCENT_RED, 4.0)


func _on_boss_defeated(_boss_id: StringName) -> void:
	_show_alert("COLOSSO DE CERCO DESTRUÍDO! SETOR ASSEGURADO!", FrontlineTheme.ACCENT_GREEN, 3.5)


func _on_radio_transmission(speaker: String, message: String) -> void:
	if _radio_panel == null or _radio_speaker_lbl == null or _radio_msg_lbl == null:
		return
	_radio_speaker_lbl.text = "RÁDIO TÁTICO // %s" % speaker.to_upper()
	_radio_msg_lbl.text = message
	_radio_panel.visible = true
	_radio_timer = 6.5


func _build_field_objective_card(wave_vbox: VBoxContainer) -> void:
	_field_card = PanelContainer.new()
	_field_card.name = "FieldObjectiveCard"
	_field_card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(
		Color(0.047, 0.069, 0.10, 0.94), Color(0.58, 0.62, 0.57, 0.65), 1, 3, 8, 5
	))
	_field_card.hide()
	wave_vbox.add_child(_field_card)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	_field_card.add_child(content)
	var row := HBoxContainer.new()
	content.add_child(row)
	_field_title = Label.new()
	_field_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_field_title.add_theme_font_size_override("font_size", 13)
	row.add_child(_field_title)
	_field_timer = Label.new()
	_field_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_field_timer.add_theme_font_size_override("font_size", 12)
	row.add_child(_field_timer)
	_field_progress = ProgressBar.new()
	_field_progress.show_percentage = false
	_field_progress.max_value = 1.0
	_field_progress.custom_minimum_size.y = 5.0
	_field_progress.add_theme_stylebox_override("background", FrontlineTheme.make_panel_style(Color(0.09, 0.13, 0.17), Color.TRANSPARENT, 0, 2, 0, 0))
	content.add_child(_field_progress)
	_field_reward = Label.new()
	_field_reward.add_theme_font_size_override("font_size", 11)
	_field_reward.modulate = Color(0.81, 0.87, 0.90)
	_field_reward.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_field_reward)


func _on_field_objective_updated(active: bool, objective: StringName, title: String, progress: float, seconds: float, _pos: Vector3) -> void:
	if _field_card == null:
		return
	_field_card.visible = active
	if not active:
		_field_kind = &""
		return
	var tint: Color = FieldObjectiveNode.tint_for(objective)
	if _field_kind != objective:
		_field_kind = objective
		_field_title.text = "◆  %s" % title
		_field_title.modulate = tint
		_field_reward.text = FieldObjectiveManager.reward_for(objective)
		_field_progress.add_theme_stylebox_override("fill", FrontlineTheme.make_panel_style(tint, Color.TRANSPARENT, 0, 2, 0, 0))
		_show_alert("NOVO OBJETIVO DE CAMPO", tint, 2.15)
	_field_timer.text = "%02ds" % ceili(seconds)
	_field_timer.modulate = FrontlineTheme.ACCENT_RED if seconds <= 10.0 else Color(0.90, 0.94, 0.96)
	_field_progress.value = progress


func _on_field_objective_resolved(success: bool, title: String, reward: String) -> void:
	if success:
		_show_alert("%s concluído • %s" % [title, reward], FrontlineTheme.ACCENT_GREEN, 3.4)
	else:
		_show_alert("%s expirou" % title, FrontlineTheme.ACCENT_AMBER, 2.8)


func _on_story_objective_updated(summary: String) -> void:
	if _story_obj_lbl != null:
		var expedition: ExpeditionDirector = _match_world.expedition if _match_world != null else null
		_story_obj_lbl.visible = not summary.is_empty() and (expedition == null or expedition.can_build())
		_story_obj_lbl.text = "OBJETIVO: %s" % summary


func _on_local_player_damaged(trauma: float) -> void:
	_damage_flash_alpha = clampf(maxf(_damage_flash_alpha, trauma * 0.85), 0.0, 0.42)


func _refresh_boss_bar() -> void:
	if boss_bar_panel == null or not is_inside_tree():
		return
	var active_boss: EnemyBoss = null
	for node: Node in get_tree().get_nodes_in_group(&"bosses"):
		var b := node as EnemyBoss
		if b != null and is_instance_valid(b) and b.health > 0.0:
			active_boss = b
			break
	if active_boss == null:
		boss_bar_panel.visible = false
		return
	boss_bar_panel.visible = true
	boss_hp_bar.max_value = active_boss.max_health
	boss_hp_bar.value = active_boss.health
	boss_phase_lbl.text = "FASE 2 — FÚRIA" if active_boss.boss_phase >= 2 else "FASE 1"


func _adjust_volume(delta: float) -> void:
	AudioManager.set_master_volume(AudioManager.master_volume_linear + delta)
	SaveManager.save_audio_settings()
	_refresh_audio_controls()


func _refresh_audio_controls() -> void:
	if vol_label != null:
		vol_label.text = "%d%%" % roundi(AudioManager.master_volume_linear * 100.0)
	if mute_btn != null:
		mute_btn.text = "MUDO: SIM" if AudioManager.is_muted else "MUDO: NÃO"


func _refresh_control_prompts() -> void:
	var pad: bool = InputDeviceManager.is_using_gamepad()
	weapon_chips_lbl.visible = pad
	if pad:
		weapon_chips_lbl.text = "L3  Correr   •   R3  Agachar   •   X  Recarregar"
		action_hint_lbl.text = "D-Pad  Estrutura   •   A  Construir   •   B  Cancelar"
		if card_picker_sub != null:
			card_picker_sub.text = "Pressione [X] Carta 1  •  [Y] Carta 2  •  [B] Carta 3   (ou D-Pad ◄/► + [A])"
		if pause_resume_btn != null:
			pause_resume_btn.text = "CONTINUAR [B / MENU]"
	else:
		weapon_chips_lbl.text = "[1–4] Armas • [SHIFT] Sprint • [C] Agachar"
		action_hint_lbl.text = "[5–8] ESTRUTURA   •   [LMB] CONFIRMAR   •   [RMB/ESC] CANCELAR"
		if card_picker_sub != null:
			card_picker_sub.text = "Clique em uma carta ou pressione [1] [2] [3]"
		if pause_resume_btn != null:
			pause_resume_btn.text = "CONTINUAR [ESC]"
	if not pause_panel.visible:
		_pause_preview_gamepad = pad
	_refresh_pause_commands_grid()
	_refresh_ready_prompt()
	_refresh_local_player_bars()
	for idx: int in range(_card_buttons.size()):
		if is_instance_valid(_card_buttons[idx]):
			_card_buttons[idx].text = _get_card_button_text(idx)
	_on_fullscreen_changed(InputDeviceManager.is_fullscreen())


func _build_organized_pause_tabs() -> void:
	var pause_vbox := get_node_or_null("PausePanel/VBox") as VBoxContainer
	if pause_vbox == null or pause_tabs != null:
		return
	if pause_controls_guide != null:
		pause_controls_guide.visible = false

	pause_tabs = TabContainer.new()
	pause_tabs.name = "PauseTabs"
	pause_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pause_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pause_vbox.add_child(pause_tabs)
	pause_vbox.move_child(pause_tabs, 1)

	# ABA 1: COMANDOS ORGANIZADOS
	var tab_cmd := VBoxContainer.new()
	tab_cmd.name = "COMANDOS"
	tab_cmd.add_theme_constant_override("separation", 8)
	pause_tabs.add_child(tab_cmd)

	var cmd_header := HBoxContainer.new()
	cmd_header.add_theme_constant_override("separation", 10)
	tab_cmd.add_child(cmd_header)

	_pause_mode_badge = Label.new()
	_pause_mode_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_mode_badge.add_theme_font_size_override("font_size", 13)
	_pause_mode_badge.modulate = FrontlineTheme.ACCENT_AMBER
	cmd_header.add_child(_pause_mode_badge)

	_pause_toggle_device_btn = Button.new()
	_pause_toggle_device_btn.text = "ALTERNAR GUIA: XBOX / PC"
	_pause_toggle_device_btn.pressed.connect(func() -> void:
		_pause_preview_gamepad = not _pause_preview_gamepad
		_refresh_pause_commands_grid()
	)
	cmd_header.add_child(_pause_toggle_device_btn)

	_pause_guide_scroll = ScrollContainer.new()
	_pause_guide_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_guide_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_cmd.add_child(_pause_guide_scroll)
	_pause_guide_grid = GridContainer.new()
	_pause_guide_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_guide_grid.columns = 2
	_pause_guide_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_guide_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_guide_grid.add_theme_constant_override("h_separation", 10)
	_pause_guide_grid.add_theme_constant_override("v_separation", 10)
	_pause_guide_scroll.add_child(_pause_guide_grid)

	# ABA 2: REGRAS & REDE DO CORE
	var tab_rules := VBoxContainer.new()
	tab_rules.name = "REGRAS & REDE DO CORE"
	tab_rules.add_theme_constant_override("separation", 10)
	pause_tabs.add_child(tab_rules)

	_add_rule_card(
		tab_rules,
		"REDE DE ENERGIA DO CORE & TORRETAS (NV 1 A NV 5)",
		FrontlineTheme.ACCENT_CYAN,
		"A Rede do CORE expande conforme você avança nas ondas e biomas:\n• Onda 01: 4 Torres → Onda 05: 8 Torres → Onda 09+: até 10 Torres por jogador + 5 Barreiras!\n• Evolua suas torretas até o Nível 5 (anel carmesim) e desmonte com [V] (PC) / segurar [B] (Xbox) para reaver 60%."
	)
	_add_rule_card(
		tab_rules,
		"PORTAL DE TRANSIÇÃO DE FASE & MODO HORDA MULTI-BIOMA",
		Color(0.68, 0.45, 1.0),
		"Ao derrotar os Chefes de um bloco de fase, um Portal Dimensional abre no centro da praça!\n• Entre no Portal para saltar para o próximo bioma (Oceano, Floresta, Cânion, Caldeira de Lava).\n• 100% da sucata investida em torretas é reembolsada (+120 bônus), mantendo todas as suas Cartas Roguelike!"
	)
	_add_rule_card(
		tab_rules,
		"CONTROLE MANUAL DE TORRETAS (+30% CADÊNCIA • +15% DANO)",
		FrontlineTheme.ACCENT_AMBER,
		"Aproxime-se de qualquer Metralhadora, Canhão ou Gelo e assuma o comando direto ([G] no PC / segurar [X] no Xbox).\n• Abates operando a torreta manualmente concedem 100% de sucatas ativas. Use Dash ou [G] para sair no PC."
	)
	_add_rule_card(
		tab_rules,
		"ECONOMIA ATIVA & PRIORIDADE DE FOCO",
		FrontlineTheme.ACCENT_GREEN,
		"• Abates com sua arma/habilidades rendem o dobro de sucatas em comparação a kills automáticas de torretas.\n• Alterne o foco das torretas com [T] (PC) ou toque rápido em [Y] (Xbox): CORE → PRÓXIMO → MAIS FORTE."
	)

	# ABA 3: CÂMERA & ÁUDIO
	var tab_cam := VBoxContainer.new()
	tab_cam.name = "CÂMERA & ÁUDIO"
	tab_cam.add_theme_constant_override("separation", 12)
	pause_tabs.add_child(tab_cam)

	var zoom_card := PanelContainer.new()
	zoom_card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_CARD, FrontlineTheme.BORDER_SUBTLE, 1, 4, 14, 12))
	tab_cam.add_child(zoom_card)
	var zvbox := VBoxContainer.new()
	zvbox.add_theme_constant_override("separation", 8)
	zoom_card.add_child(zvbox)

	var zhead := Label.new()
	zhead.text = "ZOOM TÁTICO DA CÂMERA (VEJA DETALHES DE PERTO OU AMPLIE O MAPA)"
	zhead.add_theme_font_size_override("font_size", 13)
	zhead.modulate = FrontlineTheme.ACCENT_CYAN
	zvbox.add_child(zhead)

	var zrow := HBoxContainer.new()
	zrow.add_theme_constant_override("separation", 8)
	zvbox.add_child(zrow)

	for preset: Dictionary in [
		{"lbl": "PERTO (65%)", "val": 0.65},
		{"lbl": "TÁTICO (100%)", "val": 1.00},
		{"lbl": "AMPLO (135%)", "val": 1.35},
	]:
		var pbtn := Button.new()
		pbtn.text = str(preset["lbl"])
		pbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pval: float = float(preset["val"])
		pbtn.pressed.connect(func() -> void: _set_pause_zoom(pval))
		zrow.add_child(pbtn)

	var zminus := Button.new()
	zminus.text = " - "
	zminus.custom_minimum_size = Vector2(46, 0)
	zminus.pressed.connect(func() -> void: _set_pause_zoom(SaveManager.get_camera_zoom() - 0.10))
	zrow.add_child(zminus)

	_pause_zoom_lbl = Label.new()
	_pause_zoom_lbl.custom_minimum_size = Vector2(62, 0)
	_pause_zoom_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zrow.add_child(_pause_zoom_lbl)

	var zplus := Button.new()
	zplus.text = " + "
	zplus.custom_minimum_size = Vector2(46, 0)
	zplus.pressed.connect(func() -> void: _set_pause_zoom(SaveManager.get_camera_zoom() + 0.10))
	zrow.add_child(zplus)

	var rhead := Label.new()
	rhead.text = "ROTAÇÃO ORBITAL DA CÂMERA (360°)"
	rhead.add_theme_font_size_override("font_size", 12)
	rhead.modulate = FrontlineTheme.ACCENT_AMBER
	zvbox.add_child(rhead)

	var rrow := HBoxContainer.new()
	rrow.add_theme_constant_override("separation", 8)
	zvbox.add_child(rrow)
	for rot_btn_spec: Dictionary in [
		{"lbl": "GIRAR -45°", "act": "left"},
		{"lbl": "RESET (-38°)", "act": "reset"},
		{"lbl": "GIRAR +45°", "act": "right"},
	]:
		var rbtn := Button.new()
		rbtn.text = str(rot_btn_spec["lbl"])
		rbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var r_act: String = str(rot_btn_spec["act"])
		rbtn.pressed.connect(func() -> void:
			if _match_world == null:
				return
			var lp: PlayerSoldier = _match_world.get_local_player()
			if lp == null:
				return
			if r_act == "left":
				lp.adjust_camera_yaw(deg_to_rad(45.0))
			elif r_act == "right":
				lp.adjust_camera_yaw(deg_to_rad(-45.0))
			else:
				lp.reset_camera_yaw()
		)
		rrow.add_child(rbtn)

	_pause_cam_mode_btn = Button.new()
	_pause_cam_mode_btn.pressed.connect(func() -> void:
		if _match_world == null:
			return
		var lp: PlayerSoldier = _match_world.get_local_player()
		if lp != null:
			lp.toggle_camera_mode(true)
			_refresh_pause_zoom_label()
	)
	zvbox.add_child(_pause_cam_mode_btn)

	var audio_row := get_node_or_null("PausePanel/VBox/AudioRow") as HBoxContainer
	if audio_row != null:
		var audio_card := PanelContainer.new()
		audio_card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_CARD, FrontlineTheme.BORDER_SUBTLE, 1, 4, 14, 12))
		tab_cam.add_child(audio_card)
		audio_row.reparent(audio_card, false)

	_pause_preview_gamepad = InputDeviceManager.is_using_gamepad()
	_refresh_pause_commands_grid()
	_refresh_pause_zoom_label()


func _add_rule_card(parent: VBoxContainer, title_txt: String, col: Color, body_txt: String) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_CARD, col * Color(1, 1, 1, 0.70), 1, 4, 14, 10))
	parent.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)
	var tl := Label.new()
	tl.text = title_txt
	tl.add_theme_font_size_override("font_size", 13)
	var df: Font = FrontlineTheme.get_display_font()
	if df != null:
		tl.add_theme_font_override("font", df)
	tl.modulate = col
	vb.add_child(tl)
	var bl := Label.new()
	bl.text = body_txt
	bl.add_theme_font_size_override("font_size", 12)
	bl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bl.modulate = FrontlineTheme.TEXT_MAIN
	vb.add_child(bl)


func _refresh_pause_commands_grid() -> void:
	if _pause_guide_grid == null:
		return
	for child: Node in _pause_guide_grid.get_children():
		_pause_guide_grid.remove_child(child)
		child.queue_free()
	var is_pad: bool = _pause_preview_gamepad
	_pause_guide_grid.columns = 3 if is_pad else 2
	if _pause_mode_badge != null:
		_pause_mode_badge.text = "CONTROLE  •  LB/RB Abas  •  LT/RT Rolar" if is_pad else "GUIA ATUAL: TECLADO & MOUSE"

	var sections: Array[Dictionary] = []
	if is_pad:
		sections = [
			{"title": "MOVIMENTO", "col": FrontlineTheme.ACCENT_CYAN, "lines": [
				"Analógico esquerdo  Mover",
				"L3 em movimento  Iniciar / parar corrida",
				"Segurar R3  Agachar",
				"A  Pular   |   L3 + R3  Dash",
			]},
			{"title": "COMBATE E ARSENAL", "col": FrontlineTheme.ACCENT_AMBER, "lines": [
				"Analógico direito  Mirar   |   RT  Disparar",
				"LT  Mirar pela arma em FPS   |   X  Recarregar",
				"LB  Granada   |   RB  Mina",
				"VIEW + LB/RB  Arma anterior / seguinte",
				"VIEW + LT + D-Pad ↑ → ↓ ←  Selecionar ou comprar",
				"↑ Assalto   → Plasma   ↓ Granada   ← Sniper",
			]},
			{"title": "DEFESA E INTERAÇÃO", "col": FrontlineTheme.ACCENT_GREEN, "lines": [
				"D-Pad ↑ → ↓ ←  Metralhadora / Canhão / Gelo / Barreira",
				"A  Construir   |   B  Cancelar construção",
				"B  Evoluir   |   Segurar B  Desmontar",
				"Y  Alternar foco da torreta",
				"Segurar Y  Reparar, reanimar, operar relé ou sobrecarregar",
				"Segurar X  Operar torreta   |   RT  Atirar   |   X/B/A  Sair",
			]},
			{"title": "CÂMERAS E LUNETA", "col": FrontlineTheme.ACCENT_CYAN, "lines": [
				"VIEW + L3  Alternar FPS / isométrica",
				"VIEW + D-Pad ←/→  Girar câmera isométrica",
				"VIEW + D-Pad ↑/↓  Aproximar / afastar no isométrico",
				"VIEW + R3  Centralizar câmera isométrica",
				"Com LT na Sniper, D-Pad ↑/↓  Regular zoom da luneta",
			]},
			{"title": "ONDAS E CARTAS", "col": FrontlineTheme.ACCENT_AMBER, "lines": [
				"LB + RB  Pronto / pular preparação",
				"X / Y / B  Escolher carta 1 / 2 / 3",
				"D-Pad + A  Navegar e confirmar carta",
				"LB no seletor  Trocar oferta de cartas",
			]},
			{"title": "PLACAR E MENUS", "col": FrontlineTheme.TEXT_MAIN, "lines": [
				"Segurar VIEW  Placar e extrato",
				"MENU  Abrir / fechar pausa   |   B  Voltar",
				"D-Pad / analógico esquerdo  Navegar   |   A  Confirmar",
				"LB/RB  Abas da pausa   |   LT/RT  Rolar este guia",
				"Tela cheia, zoom e opções  Selecione na pausa com A",
			]},
		]
	else:
		sections = [
			{"title": "MOVIMENTO & CÂMERA", "col": FrontlineTheme.ACCENT_CYAN, "lines": [
				"• [W A S D]: Mover Soldado (sobe rampas)",
				"• [Mouse] Mirar | [ALT ESQ.] Dash | [ESPAÇO] Pular",
				"• [SHIFT] Sprint | [C] Agachar",
				"• [RMB/MMB + Arrastar] ou [◄ / ►]: Girar Câmera 360°",
				"• [HOME] Reset | [RODA/+-] Zoom | [F5] Alternar FPS ↔ Iso",
			]},
			{"title": "COMBATE & ARMAS", "col": FrontlineTheme.ACCENT_AMBER, "lines": [
				"• [LMB] Disparar | [RMB] Mira Precisa ADS (no modo FPS)",
				"• [R]: Recarregar munição",
				"• [Q] / [F]: Granada / Mina de Proximidade",
				"• [1–4] Seleção direta | [Z/X] Alternar | [Roda] Alternar em FPS",
			]},
			{"title": "CONSTRUÇÃO & TORRETAS", "col": FrontlineTheme.ACCENT_GREEN, "lines": [
				"• [B] Modo Construção | [5–8] Escolher estrutura",
				"• [G] Assumir/Sair Controle Manual da Torreta",
				"• [U] Evoluir | Segurar [V] Desmontar (60%)",
				"• [E] Reparar / Sobrecarga | [T] Mudar Foco",
			]},
			{"title": "EQUIPE & MENUS", "col": FrontlineTheme.TEXT_MAIN, "lines": [
				"• [F1] / [ENTER]: Pular preparação",
				"• [1 / 2 / 3]: Escolher carta Roguelike",
				"• [TAB/CAPS LOCK]: Roda de armas e scanner",
				"• [F2]: Placar, Cartas & Extrato | [F11] Full",
				"• [ESC]: Abrir/Fechar Menu Tático",
			]},
		]

	var disp_f: Font = FrontlineTheme.get_display_font()
	for sec: Dictionary in sections:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var c_col: Color = sec["col"]
		card.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(FrontlineTheme.BG_CARD, c_col * Color(1, 1, 1, 0.55), 1, 4, 12, 8))
		var cvb := VBoxContainer.new()
		cvb.add_theme_constant_override("separation", 4)
		card.add_child(cvb)
		var hdr := Label.new()
		hdr.text = str(sec["title"])
		hdr.add_theme_font_size_override("font_size", 13)
		if disp_f != null:
			hdr.add_theme_font_override("font", disp_f)
		hdr.modulate = c_col
		cvb.add_child(hdr)
		var body := Label.new()
		body.text = "\n".join(PackedStringArray(sec["lines"]))
		body.add_theme_font_size_override("font_size", 14)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cvb.add_child(body)
		_pause_guide_grid.add_child(card)


func _set_pause_zoom(val: float) -> void:
	var clamped: float = clampf(val, 0.55, 1.40)
	SaveManager.set_setting("camera_zoom", clamped, true)
	if _match_world != null:
		var p: PlayerSoldier = _match_world.get_local_player()
		if p != null:
			p.set_camera_zoom(clamped)
	_refresh_pause_zoom_label()


func _refresh_pause_zoom_label() -> void:
	if _pause_zoom_lbl != null:
		_pause_zoom_lbl.text = "%d%%" % roundi(SaveManager.get_camera_zoom() * 100.0)
	if _pause_cam_mode_btn != null:
		var is_fps: bool = SaveManager.is_fps_camera_mode()
		if _match_world != null:
			var lp: PlayerSoldier = _match_world.get_local_player()
			if lp != null:
				is_fps = lp.is_fps_mode()
		_pause_cam_mode_btn.text = "MODO DE CÂMERA: FPS (1ª PESSOA) — ALTERNAR PARA ISOMÉTRICA [F5]" if is_fps else "MODO DE CÂMERA: ISOMÉTRICA 3D — ALTERNAR PARA FPS [F5]"
		_pause_cam_mode_btn.modulate = FrontlineTheme.ACCENT_AMBER if is_fps else FrontlineTheme.ACCENT_CYAN


func _show_alert(msg: String, color: Color, duration: float) -> void:
	alert_label.text = msg
	alert_label.modulate = color
	alert_panel.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.06, 0.08, 0.12, 0.92), color, 2, 4, 14, 7))
	alert_panel.visible = true
	_alert_timer = duration


func _get_rarity_color(rarity: int) -> Color:
	match rarity:
		CardData.Rarity.UNCOMMON:
			return FrontlineTheme.ACCENT_GREEN
		CardData.Rarity.RARE:
			return FrontlineTheme.ACCENT_CYAN
		CardData.Rarity.EPIC:
			return Color(0.85, 0.42, 1.0)
		CardData.Rarity.LEGENDARY:
			return FrontlineTheme.ACCENT_AMBER
		_:
			return FrontlineTheme.TEXT_MAIN


func _get_rarity_name(rarity: int) -> String:
	match rarity:
		CardData.Rarity.UNCOMMON:
			return "INCOMUM"
		CardData.Rarity.RARE:
			return "RARA"
		CardData.Rarity.EPIC:
			return "ÉPICA"
		CardData.Rarity.LEGENDARY:
			return "LENDÁRIA"
		_:
			return "COMUM"


func _get_category_name(cat: int) -> String:
	match cat:
		CardData.CardCategory.WEAPON:
			return "ARMA"
		CardData.CardCategory.TURRET:
			return "TORRETA"
		CardData.CardCategory.CHARACTER:
			return "SOLDADO"
		CardData.CardCategory.TEAM:
			return "EQUIPE"
		CardData.CardCategory.LEGENDARY:
			return "LENDÁRIA"
		_:
			return "GERAL"


func _build_stage14_hud_overlays() -> void:
	# 1. Banner de perigo ambiental (Lava ativa / Água rasa)
	_hazard_banner = PanelContainer.new()
	_hazard_banner.name = "HazardAlertBanner"
	_hazard_banner.visible = false
	_hazard_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hazard_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hazard_banner.offset_left = -240.0
	_hazard_banner.offset_right = 240.0
	_hazard_banner.offset_top = 152.0
	_hazard_banner.offset_bottom = 192.0
	_hazard_banner.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.22, 0.04, 0.02, 0.94), Color(1.0, 0.36, 0.08), 2, 5, 16, 8))
	add_child(_hazard_banner)

	_hazard_banner_lbl = Label.new()
	_hazard_banner_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hazard_banner_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var df: Font = FrontlineTheme.get_display_font()
	if df != null:
		_hazard_banner_lbl.add_theme_font_override("font", df)
	_hazard_banner_lbl.add_theme_font_size_override("font_size", 15)
	_hazard_banner_lbl.modulate = Color(1.0, 0.72, 0.25)
	_hazard_banner.add_child(_hazard_banner_lbl)

	# 2. Overlay de Salto Dimensional (Portal de Transição de Fase)
	_warp_overlay = PanelContainer.new()
	_warp_overlay.name = "StageWarpOverlay"
	_warp_overlay.visible = false
	_warp_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_warp_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warp_overlay.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.03, 0.08, 0.16, 0.88), Color(0.24, 0.92, 1.0), 3, 0, 48, 48))
	add_child(_warp_overlay)

	var wcenter := CenterContainer.new()
	wcenter.set_anchors_preset(Control.PRESET_FULL_RECT)
	_warp_overlay.add_child(wcenter)

	var wbox := VBoxContainer.new()
	wbox.custom_minimum_size = Vector2(680, 0)
	wbox.add_theme_constant_override("separation", 12)
	wcenter.add_child(wbox)

	var wtitle := Label.new()
	wtitle.text = "SALTO ORBITAL INICIADO"
	wtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if df != null:
		wtitle.add_theme_font_override("font", df)
	wtitle.add_theme_font_size_override("font_size", 32)
	wtitle.modulate = Color(0.28, 0.94, 1.0)
	wbox.add_child(wtitle)

	_warp_biome_lbl = Label.new()
	_warp_biome_lbl.text = "TRANSPORTANDO PARA NOVA ZONA..."
	_warp_biome_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if df != null:
		_warp_biome_lbl.add_theme_font_override("font", df)
	_warp_biome_lbl.add_theme_font_size_override("font_size", 20)
	_warp_biome_lbl.modulate = FrontlineTheme.ACCENT_AMBER
	wbox.add_child(_warp_biome_lbl)

	var wsub := Label.new()
	wsub.text = "100% DA SUCATA DE TORRETAS REEMBOLSADA (+120 BÔNUS DE RECONSTRUÇÃO) • CARTAS PRESERVADAS"
	wsub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wsub.add_theme_font_size_override("font_size", 13)
	wsub.modulate = FrontlineTheme.TEXT_MAIN
	wbox.add_child(wsub)

	_warp_bar = ProgressBar.new()
	_warp_bar.custom_minimum_size = Vector2(520, 14)
	_warp_bar.max_value = 100.0
	_warp_bar.value = 0.0
	_warp_bar.show_percentage = false
	_warp_bar.add_theme_stylebox_override("fill", FrontlineTheme.make_bar_fill(Color(0.28, 0.92, 1.0)))
	wbox.add_child(_warp_bar)


func _on_local_hazard_state_changed(hazard_type: StringName, active: bool) -> void:
	if hazard_type == &"lava":
		_hazard_lava_active = active
	elif hazard_type == &"water":
		_hazard_water_active = active
	if _hazard_banner == null or _hazard_banner_lbl == null:
		return
	if _hazard_lava_active:
		_hazard_banner.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.24, 0.04, 0.02, 0.95), Color(1.0, 0.32, 0.06), 2, 5, 16, 8))
		_hazard_banner_lbl.text = "PERIGO: SOLO DE LAVA! SAIA DA FISSURA!"
		_hazard_banner_lbl.modulate = Color(1.0, 0.72, 0.22)
		_hazard_banner.visible = true
	elif _hazard_water_active:
		_hazard_banner.add_theme_stylebox_override("panel", FrontlineTheme.make_panel_style(Color(0.03, 0.14, 0.20, 0.90), Color(0.24, 0.85, 0.96), 2, 5, 16, 8))
		_hazard_banner_lbl.text = "ÁGUA RASA (-18% VELOCIDADE)"
		_hazard_banner_lbl.modulate = Color(0.45, 0.92, 1.0)
		_hazard_banner.visible = true
	else:
		_hazard_banner.visible = false


func _on_stage_portal_spawned(_world_pos: Vector3, next_map_name: String) -> void:
	_show_alert("PORTAL DIMENSIONAL ABERTO NO CENTRO — ENTRE PARA AVANÇAR: %s!" % next_map_name.to_upper(), Color(0.68, 0.45, 1.0), 5.0)


func _on_stage_transition_started(_next_map_id: StringName, next_map_name: String, stage_number: int) -> void:
	if _warp_overlay != null:
		_warp_overlay.visible = false
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	if chrono_warp_overlay == null:
		chrono_warp_overlay = ChronoWarpOverlay.new()
		chrono_warp_overlay.name = "ChronoWarpOverlay"
		add_child(chrono_warp_overlay)
	chrono_warp_overlay.play_time_warp(next_map_name, stage_number)
