extends Node
## Autoload central de Configurações do Projeto Frontline (Gráficos, Áudio, Sensibilidade e Controles PC + Xbox).
## Persiste em `user://settings.cfg` via ConfigFile, carrega no boot e aplica em tempo real.

signal settings_changed
signal controls_changed

const DEFAULT_CONFIG_PATH: String = "user://settings.cfg"

const QUALITY_LABELS: Array[String] = ["Baixo", "Médio", "Alto", "Ultra"]
const RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
]
const WINDOW_MODE_LABELS: Array[String] = ["Tela Cheia", "Janela", "Sem Bordas"]

## Catálogo completo de TODAS as ações jogáveis customizáveis (Teclado/Mouse + Controle padrão Xbox).
const REMAPPABLE_ACTIONS: Array[Dictionary] = [
	# MOVIMENTAÇÃO
	{"category": "MOVIMENTAÇÃO", "action": &"move_up", "label": "Mover para Frente", "xbox_hint": "Analógico E ▲"},
	{"category": "MOVIMENTAÇÃO", "action": &"move_down", "label": "Mover para Trás", "xbox_hint": "Analógico E ▼"},
	{"category": "MOVIMENTAÇÃO", "action": &"move_left", "label": "Mover para Esquerda", "xbox_hint": "Analógico E ◄"},
	{"category": "MOVIMENTAÇÃO", "action": &"move_right", "label": "Mover para Direita", "xbox_hint": "Analógico E ►"},
	{"category": "MOVIMENTAÇÃO", "action": &"sprint", "label": "Correr (Sprint)", "xbox_hint": "L3"},
	{"category": "MOVIMENTAÇÃO", "action": &"jump", "label": "Pular", "xbox_hint": "A"},
	{"category": "MOVIMENTAÇÃO", "action": &"crouch", "label": "Agachar", "xbox_hint": "R3"},
	{"category": "MOVIMENTAÇÃO", "action": &"dash", "label": "Esquiva (Dash)", "xbox_hint": "L3 + R3"},

	# COMBATE & ARSENAL
	{"category": "COMBATE & ARSENAL", "action": &"fire", "label": "Atirar", "xbox_hint": "RT"},
	{"category": "COMBATE & ARSENAL", "action": &"aim_down_sights", "label": "Mirar Precisão (ADS)", "xbox_hint": "LT"},
	{"category": "COMBATE & ARSENAL", "action": &"reload", "label": "Recarregar", "xbox_hint": "X"},
	{"category": "COMBATE & ARSENAL", "action": &"weapon_wheel", "label": "Roda Radial de Armas", "xbox_hint": "Atribuir botão"},
	{"category": "COMBATE & ARSENAL", "action": &"weapon_next", "label": "Próxima Arma", "xbox_hint": "View + RB"},
	{"category": "COMBATE & ARSENAL", "action": &"weapon_prev", "label": "Arma Anterior", "xbox_hint": "View + LB"},
	{"category": "COMBATE & ARSENAL", "action": &"weapon_slot_1", "label": "Arma 1 — Assalto", "xbox_hint": "View+LT+D▲"},
	{"category": "COMBATE & ARSENAL", "action": &"weapon_slot_2", "label": "Arma 2 — Plasma", "xbox_hint": "View+LT+D►"},
	{"category": "COMBATE & ARSENAL", "action": &"weapon_slot_3", "label": "Arma 3 — Granadas", "xbox_hint": "View+LT+D▼"},
	{"category": "COMBATE & ARSENAL", "action": &"weapon_slot_4", "label": "Arma 4 — Sniper", "xbox_hint": "View+LT+D◄"},

	# KIT TÁTICO & EQUIPAMENTOS
	{"category": "KIT TÁTICO & EQUIPAMENTOS", "action": &"equip_slot_1", "label": "Lançar Granada", "xbox_hint": "LB"},
	{"category": "KIT TÁTICO & EQUIPAMENTOS", "action": &"equip_slot_2", "label": "Plantar Mina de Proximidade", "xbox_hint": "RB"},
	{"category": "KIT TÁTICO & EQUIPAMENTOS", "action": &"cycle_grenade_element", "label": "Trocar Elemento da Granada", "xbox_hint": "Atribuir botão"},
	{"category": "KIT TÁTICO & EQUIPAMENTOS", "action": &"toggle_flashlight", "label": "Lanterna Tática", "xbox_hint": "Atribuir botão"},
	{"category": "KIT TÁTICO & EQUIPAMENTOS", "action": &"bio_scanner_pulse", "label": "Pulso Bio-Scanner", "xbox_hint": "Atribuir botão"},
	{"category": "KIT TÁTICO & EQUIPAMENTOS", "action": &"interact", "label": "Interagir / Energizar CORE / Reviver", "xbox_hint": "Y"},

	# TORRETAS & CONSTRUÇÃO
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"structure_slot_1", "label": "Comprar Torre Metralhadora", "xbox_hint": "D-Pad ▲"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"structure_slot_2", "label": "Comprar Torre Canhão", "xbox_hint": "D-Pad ►"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"structure_slot_3", "label": "Comprar Torre Criogênica", "xbox_hint": "D-Pad ▼"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"structure_slot_4", "label": "Comprar Barreira Defensiva", "xbox_hint": "D-Pad ◄"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"build_mode", "label": "Alternar Modo Construção", "xbox_hint": "D-Pad"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"build_confirm", "label": "Confirmar Construção", "xbox_hint": "A"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"build_cancel", "label": "Cancelar Construção", "xbox_hint": "B"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"toggle_manual_turret", "label": "Entrar / Controlar Torreta", "xbox_hint": "Segurar X"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"upgrade_structure", "label": "Elevar Nível da Torreta (Upgrade)", "xbox_hint": "B"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"cycle_turret_priority", "label": "Mudar Prioridade da Torreta", "xbox_hint": "Toque Y"},
	{"category": "TORRETAS & CONSTRUÇÃO", "action": &"dismantle_structure", "label": "Desmontar Estrutura", "xbox_hint": "Segurar B"},

	# CÂMERA & SISTEMA
	{"category": "CÂMERA & SISTEMA", "action": &"toggle_camera_mode", "label": "Alternar Câmera FPS / Isométrica", "xbox_hint": "View + L3"},
	{"category": "CÂMERA & SISTEMA", "action": &"camera_rotate_left", "label": "Girar Câmera (Esquerda)", "xbox_hint": "View + D◄"},
	{"category": "CÂMERA & SISTEMA", "action": &"camera_rotate_right", "label": "Girar Câmera (Direita)", "xbox_hint": "View + D►"},
	{"category": "CÂMERA & SISTEMA", "action": &"camera_reset", "label": "Resetar Ângulo da Câmera", "xbox_hint": "View + R3"},
	{"category": "CÂMERA & SISTEMA", "action": &"skip_prep", "label": "Pronto / Pular Preparação", "xbox_hint": "LB + RB"},
	{"category": "CÂMERA & SISTEMA", "action": &"scoreboard", "label": "Placar / Modificador View", "xbox_hint": "View"},
	{"category": "CÂMERA & SISTEMA", "action": &"pause", "label": "Menu de Pausa", "xbox_hint": "Menu"},
]

var config_path: String = DEFAULT_CONFIG_PATH

# Gráficos
var quality_index: int = 3 # 0=Baixo, 1=Médio, 2=Alto, 3=Ultra
var resolution_index: int = 0 # 0=1280x720, 1=1600x900, 2=1920x1080, 3=2560x1440
var window_mode_index: int = 1 # 0=Tela Cheia, 1=Janela, 2=Sem Bordas
var vsync_enabled: bool = true

# Áudio (0.0 .. 1.0)
var master_volume: float = 0.80
var sfx_volume: float = 0.85
var music_volume: float = 0.65

# Sensibilidade
var mouse_sensitivity: int = 26 # 1 .. 100 (26 ≈ 1.0x padrão)
var gamepad_sensitivity: int = 50 # 1 .. 100 (50 ≈ 1.0x padrão)
var invert_y: bool = false

var _default_pc_bindings: Dictionary = {} # StringName -> Array[InputEvent]
var _default_xbox_bindings: Dictionary = {} # StringName -> Array[InputEvent]
var _is_loading: bool = false


func _ready() -> void:
	_capture_default_bindings()
	_sync_from_save_manager_defaults()
	if not _is_headless() and not _is_test_runner():
		load_settings()
		apply_all_settings(false)


func set_config_path_for_test(custom_path: String) -> void:
	config_path = custom_path


func _capture_default_bindings() -> void:
	_default_pc_bindings.clear()
	_default_xbox_bindings.clear()
	for spec: Dictionary in REMAPPABLE_ACTIONS:
		var act: StringName = spec["action"] as StringName
		if not InputMap.has_action(act):
			continue
		var pc_events: Array[InputEvent] = []
		var xbox_events: Array[InputEvent] = []
		for ev: InputEvent in InputMap.action_get_events(act):
			if ev is InputEventKey or ev is InputEventMouseButton:
				pc_events.append(ev.duplicate())
			elif ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				xbox_events.append(ev.duplicate())
		_default_pc_bindings[act] = pc_events
		_default_xbox_bindings[act] = xbox_events


func _sync_from_save_manager_defaults() -> void:
	if SaveManager == null:
		return
	master_volume = clampf(float(SaveManager.get_setting("master_volume", 0.80)), 0.0, 1.0)
	sfx_volume = clampf(float(SaveManager.get_setting("sfx_volume", 0.85)), 0.0, 1.0)
	music_volume = clampf(float(SaveManager.get_setting("music_volume", 0.65)), 0.0, 1.0)
	var saved_mult: float = SaveManager.get_fps_mouse_sensitivity()
	mouse_sensitivity = clampi(roundi(saved_mult * 26.0), 1, 100)
	var pad_mult: float = SaveManager.get_fps_gamepad_sensitivity()
	gamepad_sensitivity = clampi(roundi(pad_mult * 50.0), 1, 100)
	window_mode_index = 0 if bool(SaveManager.get_setting("fullscreen", false)) else 1


func get_mouse_sensitivity_multiplier() -> float:
	return clampf(float(mouse_sensitivity) / 26.0, 0.15, 3.20)


func get_gamepad_sensitivity_multiplier() -> float:
	return clampf(float(gamepad_sensitivity) / 50.0, 0.35, 2.20)


func get_resolution_vector() -> Vector2i:
	var idx: int = clampi(resolution_index, 0, RESOLUTIONS.size() - 1)
	return RESOLUTIONS[idx]


func get_resolution_label(idx: int) -> String:
	var clamped: int = clampi(idx, 0, RESOLUTIONS.size() - 1)
	var r: Vector2i = RESOLUTIONS[clamped]
	return "%dx%d" % [r.x, r.y]


func set_quality(idx: int, save_now: bool = true) -> void:
	quality_index = clampi(idx, 0, QUALITY_LABELS.size() - 1)
	apply_graphics(false)
	if save_now:
		save_settings()
	settings_changed.emit()


func set_resolution(idx: int, save_now: bool = true) -> void:
	resolution_index = clampi(idx, 0, RESOLUTIONS.size() - 1)
	apply_graphics(true)
	if save_now:
		save_settings()
	settings_changed.emit()


func set_window_mode(idx: int, save_now: bool = true) -> void:
	window_mode_index = clampi(idx, 0, WINDOW_MODE_LABELS.size() - 1)
	apply_graphics(true)
	if SaveManager != null and not _is_loading:
		var s: Dictionary = SaveManager.profile.get("settings", {})
		s["fullscreen"] = (window_mode_index == 0)
	if save_now:
		save_settings()
	settings_changed.emit()


func set_vsync(enabled: bool, save_now: bool = true) -> void:
	vsync_enabled = enabled
	apply_graphics(false)
	if save_now:
		save_settings()
	settings_changed.emit()


func set_master_volume(val: float, save_now: bool = true) -> void:
	master_volume = clampf(val, 0.0, 1.0)
	apply_audio()
	if save_now:
		save_settings()
	settings_changed.emit()


func set_sfx_volume(val: float, save_now: bool = true) -> void:
	sfx_volume = clampf(val, 0.0, 1.0)
	apply_audio()
	if save_now:
		save_settings()
	settings_changed.emit()


func set_music_volume(val: float, save_now: bool = true) -> void:
	music_volume = clampf(val, 0.0, 1.0)
	apply_audio()
	if save_now:
		save_settings()
	settings_changed.emit()


func set_mouse_sensitivity(val: int, save_now: bool = true) -> void:
	mouse_sensitivity = clampi(val, 1, 100)
	apply_sensitivity()
	if save_now:
		save_settings()
	settings_changed.emit()


func set_gamepad_sensitivity(val: int, save_now: bool = true) -> void:
	gamepad_sensitivity = clampi(val, 1, 100)
	apply_sensitivity()
	if save_now:
		save_settings()
	settings_changed.emit()


func set_invert_y(enabled: bool, save_now: bool = true) -> void:
	invert_y = enabled
	if save_now:
		save_settings()
	settings_changed.emit()


func apply_all_settings(apply_window_geometry: bool = false) -> void:
	apply_graphics(apply_window_geometry)
	apply_audio()
	apply_sensitivity()


func apply_graphics(apply_window_geometry: bool = true) -> void:
	if _is_headless():
		return
	var vp := get_viewport()
	if vp != null:
		match quality_index:
			0:
				vp.scaling_3d_scale = 0.72
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.positional_shadow_atlas_size = 1024
				RenderingServer.directional_shadow_atlas_set_size(1024, true)
			1:
				vp.scaling_3d_scale = 0.86
				vp.msaa_3d = Viewport.MSAA_2X
				vp.positional_shadow_atlas_size = 2048
				RenderingServer.directional_shadow_atlas_set_size(2048, true)
			2:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_2X
				vp.positional_shadow_atlas_size = 2048
				RenderingServer.directional_shadow_atlas_set_size(4096, true)
			_:
				vp.scaling_3d_scale = 1.0
				vp.msaa_3d = Viewport.MSAA_4X
				vp.positional_shadow_atlas_size = 4096
				RenderingServer.directional_shadow_atlas_set_size(4096, true)
		_apply_quality_to_world_environments()

	var vsync_mode: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(vsync_mode)

	if apply_window_geometry and not _is_test_runner():
		var res: Vector2i = get_resolution_vector()
		var scr: int = DisplayServer.window_get_current_screen()
		var scr_pos: Vector2i = DisplayServer.screen_get_position(scr)
		var scr_size: Vector2i = DisplayServer.screen_get_size(scr)
		match window_mode_index:
			0:
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
			1:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
				DisplayServer.window_set_size(res)
				var centered := scr_pos + Vector2i(maxi(0, (scr_size.x - res.x) / 2), maxi(0, (scr_size.y - res.y) / 2))
				DisplayServer.window_set_position(centered)
			2:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
				DisplayServer.window_set_size(scr_size)
				DisplayServer.window_set_position(scr_pos)


func _apply_quality_to_world_environments() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var stack: Array[Node] = [tree.root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is WorldEnvironment:
			var env: Environment = (cur as WorldEnvironment).environment
			if env != null:
				env.ssao_enabled = (quality_index >= 2)
				env.glow_enabled = (quality_index >= 1)
		for child: Node in cur.get_children():
			stack.append(child)


func apply_audio() -> void:
	if AudioManager != null:
		AudioManager.set_master_volume(master_volume)
		AudioManager.set_sfx_volume(sfx_volume)
		AudioManager.set_music_volume(music_volume)
	if not _is_headless():
		var m_idx: int = AudioServer.get_bus_index(&"Master")
		if m_idx >= 0:
			AudioServer.set_bus_volume_db(m_idx, linear_to_db(maxf(master_volume, 0.0001)))
		var sfx_idx: int = AudioServer.get_bus_index(&"SFX")
		if sfx_idx >= 0:
			AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(maxf(sfx_volume, 0.0001)) + AudioManager.SFX_HEADROOM_DB)
		var mus_idx: int = AudioServer.get_bus_index(&"Music")
		if mus_idx >= 0:
			AudioServer.set_bus_volume_db(mus_idx, linear_to_db(maxf(music_volume, 0.0001)))
	if SaveManager != null and not _is_loading:
		var s: Dictionary = SaveManager.profile.get("settings", {})
		s["master_volume"] = master_volume
		s["sfx_volume"] = sfx_volume
		s["music_volume"] = music_volume


func apply_sensitivity() -> void:
	if SaveManager != null and not _is_loading:
		var s: Dictionary = SaveManager.profile.get("settings", {})
		s["fps_mouse_sensitivity"] = clampf(get_mouse_sensitivity_multiplier(), 0.4, 2.0)
		var pad_mult: float = clampf(get_gamepad_sensitivity_multiplier(), 0.4, 2.0)
		s["fps_gamepad_sensitivity"] = pad_mult
		s["gamepad_aim_sensitivity"] = pad_mult


func rebind_action(action: StringName, new_event: InputEvent, save_now: bool = true) -> bool:
	if not InputMap.has_action(action):
		return false
	if not (new_event is InputEventKey or new_event is InputEventMouseButton):
		return false

	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			InputMap.action_erase_event(action, ev)

	var clean_ev: InputEvent = new_event.duplicate()
	if clean_ev is InputEventKey:
		var ke := clean_ev as InputEventKey
		ke.pressed = false
		ke.echo = false
	elif clean_ev is InputEventMouseButton:
		var me := clean_ev as InputEventMouseButton
		me.pressed = true
		me.double_click = false
	InputMap.action_add_event(action, clean_ev)
	if save_now:
		save_settings()
	controls_changed.emit()
	settings_changed.emit()
	return true


func rebind_xbox_action(action: StringName, new_event: InputEvent, save_now: bool = true) -> bool:
	if not InputMap.has_action(action):
		return false
	if not (new_event is InputEventJoypadButton or new_event is InputEventJoypadMotion):
		return false

	# Remove apenas bindings antigos de Gamepad, preservando Teclado/Mouse intactos
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			InputMap.action_erase_event(action, ev)

	var clean_ev: InputEvent = new_event.duplicate()
	if clean_ev is InputEventJoypadButton:
		var jb := clean_ev as InputEventJoypadButton
		jb.pressed = false
		jb.pressure = 0.0
	elif clean_ev is InputEventJoypadMotion:
		var jm := clean_ev as InputEventJoypadMotion
		jm.axis_value = 1.0 if jm.axis_value >= 0.0 else -1.0
	InputMap.action_add_event(action, clean_ev)
	if save_now:
		save_settings()
	controls_changed.emit()
	settings_changed.emit()
	return true


func reset_controls_to_default(save_now: bool = true) -> void:
	for spec: Dictionary in REMAPPABLE_ACTIONS:
		var act: StringName = spec["action"] as StringName
		if not InputMap.has_action(act):
			continue
		for ev: InputEvent in InputMap.action_get_events(act):
			if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				InputMap.action_erase_event(act, ev)
		for dev_pc: Variant in (_default_pc_bindings.get(act, []) as Array):
			if dev_pc is InputEvent:
				InputMap.action_add_event(act, (dev_pc as InputEvent).duplicate())
		for dev_xb: Variant in (_default_xbox_bindings.get(act, []) as Array):
			if dev_xb is InputEvent:
				InputMap.action_add_event(act, (dev_xb as InputEvent).duplicate())
	if save_now:
		save_settings()
	controls_changed.emit()
	settings_changed.emit()


func get_action_binding_text(action: StringName) -> String:
	if not InputMap.has_action(action):
		return "—"
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var ke := ev as InputEventKey
			var code: Key = ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode
			return _format_key_ptbr(code)
		elif ev is InputEventMouseButton:
			return _format_mouse_btn_ptbr((ev as InputEventMouseButton).button_index)
	return "Não atribuído"


func get_xbox_binding_text(action: StringName) -> String:
	if InputMap.has_action(action):
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton:
				return _format_xbox_button((ev as InputEventJoypadButton).button_index)
			elif ev is InputEventJoypadMotion:
				var jm := ev as InputEventJoypadMotion
				return _format_xbox_axis(jm.axis, jm.axis_value)
	for spec: Dictionary in REMAPPABLE_ACTIONS:
		if (spec["action"] as StringName) == action:
			return str(spec.get("xbox_hint", "Atribuir botão"))
	return "Atribuir botão"


func _format_key_ptbr(code: Key) -> String:
	match code:
		KEY_SPACE:
			return "Espaço"
		KEY_SHIFT:
			return "Shift"
		KEY_CTRL:
			return "Ctrl"
		KEY_ALT:
			return "Alt"
		KEY_TAB:
			return "Tab"
		KEY_CAPSLOCK:
			return "CapsLock"
		KEY_ENTER, KEY_KP_ENTER:
			return "Enter"
		KEY_BACKSPACE:
			return "Backspace"
		KEY_ESCAPE:
			return "Esc"
		KEY_LEFT:
			return "Seta ◄"
		KEY_RIGHT:
			return "Seta ►"
		KEY_UP:
			return "Seta ▲"
		KEY_DOWN:
			return "Seta ▼"
		KEY_HOME:
			return "Home"
		_:
			var txt: String = OS.get_keycode_string(code)
			return txt.to_upper() if not txt.is_empty() else "Tecla"


func _format_mouse_btn_ptbr(btn_idx: MouseButton) -> String:
	match btn_idx:
		MOUSE_BUTTON_LEFT:
			return "Mouse Esq."
		MOUSE_BUTTON_RIGHT:
			return "Mouse Dir."
		MOUSE_BUTTON_MIDDLE:
			return "Mouse Meio"
		MOUSE_BUTTON_XBUTTON1:
			return "Mouse Lat. 1"
		MOUSE_BUTTON_XBUTTON2:
			return "Mouse Lat. 2"
		_:
			return "Mouse %d" % int(btn_idx)


func _format_xbox_button(btn: JoyButton) -> String:
	match btn:
		JOY_BUTTON_A:
			return "A"
		JOY_BUTTON_B:
			return "B"
		JOY_BUTTON_X:
			return "X"
		JOY_BUTTON_Y:
			return "Y"
		JOY_BUTTON_LEFT_SHOULDER:
			return "LB"
		JOY_BUTTON_RIGHT_SHOULDER:
			return "RB"
		JOY_BUTTON_LEFT_STICK:
			return "L3"
		JOY_BUTTON_RIGHT_STICK:
			return "R3"
		JOY_BUTTON_BACK:
			return "View"
		JOY_BUTTON_START:
			return "Menu"
		JOY_BUTTON_DPAD_UP:
			return "D-Pad ▲"
		JOY_BUTTON_DPAD_DOWN:
			return "D-Pad ▼"
		JOY_BUTTON_DPAD_LEFT:
			return "D-Pad ◄"
		JOY_BUTTON_DPAD_RIGHT:
			return "D-Pad ►"
		_:
			return "Xbox %d" % int(btn)


func _format_xbox_axis(axis: JoyAxis, val: float) -> String:
	match axis:
		JOY_AXIS_TRIGGER_LEFT:
			return "LT"
		JOY_AXIS_TRIGGER_RIGHT:
			return "RT"
		JOY_AXIS_LEFT_X:
			return "Analógico E ►" if val >= 0.0 else "Analógico E ◄"
		JOY_AXIS_LEFT_Y:
			return "Analógico E ▼" if val >= 0.0 else "Analógico E ▲"
		JOY_AXIS_RIGHT_X:
			return "Analógico D ►" if val >= 0.0 else "Analógico D ◄"
		JOY_AXIS_RIGHT_Y:
			return "Analógico D ▼" if val >= 0.0 else "Analógico D ▲"
		_:
			return "Eixo %d" % int(axis)


func save_settings() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("graphics", "quality_index", quality_index)
	cfg.set_value("graphics", "resolution_index", resolution_index)
	cfg.set_value("graphics", "window_mode_index", window_mode_index)
	cfg.set_value("graphics", "vsync_enabled", vsync_enabled)

	cfg.set_value("audio", "master_volume", master_volume)
	cfg.set_value("audio", "sfx_volume", sfx_volume)
	cfg.set_value("audio", "music_volume", music_volume)

	cfg.set_value("sensitivity", "mouse_sensitivity", mouse_sensitivity)
	cfg.set_value("sensitivity", "gamepad_sensitivity", gamepad_sensitivity)
	cfg.set_value("sensitivity", "invert_y", invert_y)

	for spec: Dictionary in REMAPPABLE_ACTIONS:
		var act: StringName = spec["action"] as StringName
		var serialized_pc: String = _serialize_primary_pc_binding(act)
		if not serialized_pc.is_empty():
			cfg.set_value("controls", String(act), serialized_pc)
		var serialized_xb: String = _serialize_primary_xbox_binding(act)
		if not serialized_xb.is_empty():
			cfg.set_value("controls_xbox", String(act), serialized_xb)

	var err: Error = cfg.save(config_path)
	return err == OK


func load_settings() -> bool:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(config_path)
	if err != OK:
		return false

	_is_loading = true
	quality_index = clampi(int(cfg.get_value("graphics", "quality_index", quality_index)), 0, QUALITY_LABELS.size() - 1)
	resolution_index = clampi(int(cfg.get_value("graphics", "resolution_index", resolution_index)), 0, RESOLUTIONS.size() - 1)
	window_mode_index = clampi(int(cfg.get_value("graphics", "window_mode_index", window_mode_index)), 0, WINDOW_MODE_LABELS.size() - 1)
	vsync_enabled = bool(cfg.get_value("graphics", "vsync_enabled", vsync_enabled))

	master_volume = clampf(float(cfg.get_value("audio", "master_volume", master_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(cfg.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)
	music_volume = clampf(float(cfg.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)

	mouse_sensitivity = clampi(int(cfg.get_value("sensitivity", "mouse_sensitivity", mouse_sensitivity)), 1, 100)
	gamepad_sensitivity = clampi(int(cfg.get_value("sensitivity", "gamepad_sensitivity", gamepad_sensitivity)), 1, 100)
	invert_y = bool(cfg.get_value("sensitivity", "invert_y", invert_y))

	for spec: Dictionary in REMAPPABLE_ACTIONS:
		var act: StringName = spec["action"] as StringName
		var raw_pc: String = str(cfg.get_value("controls", String(act), ""))
		var ev_pc: InputEvent = _deserialize_binding(raw_pc)
		if ev_pc != null:
			rebind_action(act, ev_pc, false)
		var raw_xb: String = str(cfg.get_value("controls_xbox", String(act), ""))
		var ev_xb: InputEvent = _deserialize_binding(raw_xb)
		if ev_xb != null:
			rebind_xbox_action(act, ev_xb, false)

	_is_loading = false
	settings_changed.emit()
	return true


func _serialize_primary_pc_binding(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var ke := ev as InputEventKey
			var code: int = int(ke.physical_keycode if ke.physical_keycode != KEY_NONE else ke.keycode)
			return "key:%d" % code
		elif ev is InputEventMouseButton:
			return "mouse:%d" % int((ev as InputEventMouseButton).button_index)
	return ""


func _serialize_primary_xbox_binding(action: StringName) -> String:
	if not InputMap.has_action(action):
		return ""
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton:
			return "joybtn:%d" % int((ev as InputEventJoypadButton).button_index)
		elif ev is InputEventJoypadMotion:
			var jm := ev as InputEventJoypadMotion
			var sgn: int = 1 if jm.axis_value >= 0.0 else -1
			return "joyaxis:%d:%d" % [int(jm.axis), sgn]
	return ""


func _deserialize_binding(raw: String) -> InputEvent:
	if raw.begins_with("key:"):
		var code: int = int(raw.substr(4))
		if code > 0:
			var ke := InputEventKey.new()
			ke.physical_keycode = code as Key
			return ke
	elif raw.begins_with("mouse:"):
		var btn: int = int(raw.substr(6))
		if btn > 0:
			var me := InputEventMouseButton.new()
			me.button_index = btn as MouseButton
			me.pressed = true
			return me
	elif raw.begins_with("joybtn:"):
		var jb_idx: int = int(raw.substr(7))
		if jb_idx >= 0:
			var jb := InputEventJoypadButton.new()
			jb.button_index = jb_idx as JoyButton
			return jb
	elif raw.begins_with("joyaxis:"):
		var parts: PackedStringArray = raw.substr(8).split(":")
		if parts.size() == 2:
			var jm := InputEventJoypadMotion.new()
			jm.axis = int(parts[0]) as JoyAxis
			jm.axis_value = 1.0 if int(parts[1]) >= 0 else -1.0
			return jm
	return null


func _is_headless() -> bool:
	return DisplayServer.get_name().to_lower().contains("headless")


func _is_test_runner() -> bool:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			return true
	return false
