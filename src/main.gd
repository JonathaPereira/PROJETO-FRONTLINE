class_name Main
extends Node
## Nó raiz do Projeto Frontline.
## Orquestra a transição sincronizada entre LobbyUI e MatchWorld.

const MAIN_MENU_SCENE: PackedScene = preload("res://src/systems/ui/main_menu.tscn")
const LOBBY_SCENE: PackedScene = preload("res://src/systems/ui/lobby_ui.tscn")
const MATCH_WORLD_SCENE: PackedScene = preload("res://src/systems/multiplayer/match_world.tscn")
const MENU_BACKDROP_SCENE: PackedScene = preload("res://src/maps/main_menu_backdrop_3d.tscn")

@onready var world_root: Node = $WorldRoot
@onready var ui_root: CanvasLayer = $UIRoot

var _current_main_menu: MainMenu = null
var _current_lobby: LobbyUI = null
var _current_match: MatchWorld = null
var _menu_backdrop: Node3D = null
var _fade_rect: ColorRect = null
var _fade_tween: Tween
var _loading_label: Label
var _woods_load_phase: int = 0
var _woods_load_serial: int = 0
var _woods_ready_peers: Dictionary = {}
var _woods_warmed_resources: Array[Resource] = []
var _woods_expected_peers: Array[int] = []


func _ready() -> void:
	assert(world_root != null, "WorldRoot precisa existir na cena Main.")
	assert(ui_root != null, "UIRoot precisa existir na cena Main.")
	_create_fade_overlay()
	NetworkManager.server_disconnected.connect(_on_server_disconnected)
	NetworkManager.peer_unregistered.connect(func(_peer: int) -> void: _check_woods_ready())
	_show_lobby()


func _create_fade_overlay() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	_fade_rect = ColorRect.new()
	_fade_rect.name = "TransitionFade"
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	fade_layer.add_child(_fade_rect)
	_loading_label = Label.new()
	_loading_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loading_label.add_theme_font_size_override("font_size", 24)
	_loading_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_label.hide()
	fade_layer.add_child(_loading_label)
	add_child(fade_layer)


func _play_screen_fade() -> void:
	if _fade_rect == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	if _fade_tween != null:
		_fade_tween.kill()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.72)
	_fade_tween = create_tween()
	_fade_tween.tween_property(_fade_rect, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _show_lobby() -> void:
	_woods_load_serial += 1
	_woods_load_phase = 0
	_woods_ready_peers.clear()
	_woods_warmed_resources.clear()
	InputDeviceManager.match_loading = false
	if _loading_label != null:
		_loading_label.hide()
	_clear_world_and_ui()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_menu_backdrop = MENU_BACKDROP_SCENE.instantiate() as Node3D
		world_root.add_child(_menu_backdrop)

	_current_lobby = LOBBY_SCENE.instantiate() as LobbyUI
	_current_lobby.visible = false
	_current_lobby.start_match_requested.connect(_on_start_match_requested)
	_current_lobby.solo_match_requested.connect(_on_solo_match_requested)
	_current_lobby.story_mission_requested.connect(_on_story_mission_requested)
	_current_lobby.back_to_menu_requested.connect(_on_back_to_main_menu)
	ui_root.add_child(_current_lobby)

	_current_main_menu = MAIN_MENU_SCENE.instantiate() as MainMenu
	_current_main_menu.embed_backdrop_3d = false
	_current_main_menu.solo_match_requested.connect(_on_solo_match_requested)
	_current_main_menu.story_mission_requested.connect(_on_story_mission_requested)
	_current_main_menu.start_match_requested.connect(_on_start_match_requested)
	_current_main_menu.quit_requested.connect(func() -> void: get_tree().quit(0))
	ui_root.add_child(_current_main_menu)

	AudioManager.play_music(&"menu", 1.0)
	_play_screen_fade()


func _on_open_lobby_tab(tab_idx: int) -> void:
	if _current_main_menu != null:
		_current_main_menu.visible = false
	if _current_lobby != null:
		_current_lobby.open_mode_tab(tab_idx)


func _on_back_to_main_menu() -> void:
	if _current_lobby != null:
		_current_lobby.visible = false
	if _current_main_menu != null:
		_current_main_menu.visible = true
		if not DisplayServer.get_name().to_lower().contains("headless") and _current_main_menu.btn_coop != null:
			_current_main_menu.btn_coop.grab_focus()


func _on_solo_match_requested(player_name: String, map_id: StringName = &"outpost_alpha") -> void:
	NetworkManager.start_solo_game(player_name)
	_start_match_rpc.rpc(String(map_id), 0)


func _on_story_mission_requested(player_name: String, mission_index: int) -> void:
	var m_def: Dictionary = StoryMissionCatalog.get_mission(mission_index)
	var map_id: String = str(m_def.get("map_id", "outpost_alpha"))
	NetworkManager.start_solo_game(player_name)
	_start_match_rpc.rpc(map_id, mission_index)


func _on_start_match_requested(map_id: StringName = &"outpost_alpha") -> void:
	if NetworkManager.is_host() and NetworkManager.is_network_session_active:
		_start_match_rpc.rpc(String(map_id), 0)


@rpc("authority", "call_local", "reliable")
func _start_match_rpc(map_id_str: String = "outpost_alpha", story_idx: int = 0) -> void:
	_clear_world_and_ui()
	if StringName(map_id_str) == BunkerWoods.MAP_ID:
		_prepare_woods_assets()
		return
	_mount_match(map_id_str, story_idx)
	_play_screen_fade()


func _mount_match(map_id_str: String, story_idx: int) -> void:
	_current_match = MATCH_WORLD_SCENE.instantiate() as MatchWorld
	_current_match.selected_map_id = StringName(map_id_str)
	_current_match.story_mission_index = story_idx
	_current_match.return_to_lobby_requested.connect(_on_return_to_lobby)
	world_root.add_child(_current_match)
	if _woods_load_phase > 0:
		_current_match.wave_director.set_process(false)


func _show_woods_loading(status: String) -> void:
	if _loading_label == null:
		return
	if _fade_tween != null:
		_fade_tween.kill()
		_fade_tween = null
	_fade_rect.color = Color(0.025, 0.045, 0.038, 1.0)
	_loading_label.text = "BOSQUE DO BUNKER\n%s" % status
	_loading_label.show()


func _prepare_woods_assets() -> void:
	_woods_load_serial += 1
	var serial: int = _woods_load_serial
	_woods_load_phase = 1
	InputDeviceManager.match_loading = true
	_woods_ready_peers.clear()
	if NetworkManager.is_host():
		_woods_expected_peers.clear()
		_woods_expected_peers.append(1)
		for peer: int in multiplayer.get_peers():
			_woods_expected_peers.append(peer)
	_show_woods_loading("Carregando terreno e materiais…")
	await get_tree().process_frame
	if serial != _woods_load_serial:
		return
	var kept: Array[Resource] = []
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var pending: Array[String] = []
		for path: String in BunkerWoods.WARM_ASSETS:
			if ResourceLoader.load_threaded_request(path, "", false) == OK:
				pending.append(path)
		while not pending.is_empty() and serial == _woods_load_serial:
			for index: int in range(pending.size() - 1, -1, -1):
				var path: String = pending[index]
				var status: int = ResourceLoader.load_threaded_get_status(path)
				if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					continue
				if status == ResourceLoader.THREAD_LOAD_LOADED:
					kept.append(ResourceLoader.load_threaded_get(path))
				pending.remove_at(index)
			await get_tree().process_frame
	if serial == _woods_load_serial:
		_woods_warmed_resources = kept
		_send_woods_ready(1)


func _send_woods_ready(phase: int) -> void:
	if NetworkManager.is_host():
		_record_woods_ready(1, phase)
	else:
		_woods_client_ready_rpc.rpc_id(1, phase)


@rpc("any_peer", "call_remote", "reliable")
func _woods_client_ready_rpc(phase: int) -> void:
	if NetworkManager.is_host():
		_record_woods_ready(multiplayer.get_remote_sender_id(), phase)


func _record_woods_ready(peer: int, phase: int) -> void:
	if phase != _woods_load_phase or not _woods_expected_peers.has(peer):
		return
	_woods_ready_peers[peer] = true
	_check_woods_ready()


func _check_woods_ready() -> void:
	if not NetworkManager.is_host() or _woods_load_phase == 0:
		return
	for peer: int in _woods_expected_peers:
		if NetworkManager.connected_peers.has(peer) and not _woods_ready_peers.has(peer):
			return
	if _woods_load_phase == 1:
		_mount_woods_rpc.rpc()
	else:
		_finish_woods_loading_rpc.rpc()


@rpc("authority", "call_local", "reliable")
func _mount_woods_rpc() -> void:
	var serial: int = _woods_load_serial
	_woods_load_phase = 2
	_woods_ready_peers.clear()
	_show_woods_loading("Preparando iluminação e shaders…")
	_mount_match(String(BunkerWoods.MAP_ID), 0)
	_woods_warmed_resources.clear()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		await _warm_woods_render(serial)
	if serial == _woods_load_serial:
		_show_woods_loading("Aguardando o esquadrão…")
		_send_woods_ready(2)


func _warm_woods_render(serial: int) -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(480, 270)
	viewport.world_3d = get_viewport().find_world_3d()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var camera := Camera3D.new()
	viewport.add_child(camera)
	camera.make_current()
	for shot: Array in [
		[Vector3(0.6, 7.7, -23), Vector3(0, 8.1, -10)],
		[Vector3(0, 1.62, 25), Vector3(0, 2.1, 38)],
		[Vector3(13.6, 1.68, 29.9), Vector3(7.1, 2.1, 26.5)],
	]:
		if serial != _woods_load_serial:
			break
		camera.position = shot[0]
		camera.look_at(shot[1])
		for _frame: int in 3:
			await RenderingServer.frame_post_draw
	viewport.queue_free()


@rpc("authority", "call_local", "reliable")
func _finish_woods_loading_rpc() -> void:
	_woods_load_phase = 0
	InputDeviceManager.match_loading = false
	if _current_match != null:
		_current_match.wave_director.set_process(true)
	if _loading_label != null:
		_loading_label.hide()
	_play_screen_fade()


func _on_return_to_lobby() -> void:
	NetworkManager.disconnect_game()
	_show_lobby()


func _on_server_disconnected() -> void:
	if _current_match != null or _woods_load_phase > 0:
		_show_lobby()


func _clear_world_and_ui() -> void:
	if _current_match != null:
		_current_match.queue_free()
		_current_match = null
	if _current_main_menu != null:
		_current_main_menu.queue_free()
		_current_main_menu = null
	if _current_lobby != null:
		_current_lobby.queue_free()
		_current_lobby = null
	if _menu_backdrop != null:
		_menu_backdrop.queue_free()
		_menu_backdrop = null
	for child: Node in world_root.get_children():
		child.queue_free()
	for child: Node in ui_root.get_children():
		child.queue_free()
