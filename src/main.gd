class_name Main
extends Node
## Nó raiz do Projeto Frontline.
## Orquestra a transição sincronizada entre LobbyUI e MatchWorld.

const LOBBY_SCENE: PackedScene = preload("res://src/systems/ui/lobby_ui.tscn")
const MATCH_WORLD_SCENE: PackedScene = preload("res://src/systems/multiplayer/match_world.tscn")
const MENU_BACKDROP_SCENE: PackedScene = preload("res://src/maps/menu_backdrop_3d.tscn")

@onready var world_root: Node = $WorldRoot
@onready var ui_root: CanvasLayer = $UIRoot

var _current_lobby: LobbyUI = null
var _current_match: MatchWorld = null
var _menu_backdrop: MenuBackdrop3D = null
var _fade_rect: ColorRect = null


func _ready() -> void:
	assert(world_root != null, "WorldRoot precisa existir na cena Main.")
	assert(ui_root != null, "UIRoot precisa existir na cena Main.")
	_create_fade_overlay()
	NetworkManager.server_disconnected.connect(_on_server_disconnected)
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
	add_child(fade_layer)


func _play_screen_fade() -> void:
	if _fade_rect == null or DisplayServer.get_name().to_lower().contains("headless"):
		return
	_fade_rect.color = Color(0.0, 0.0, 0.0, 0.72)
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _show_lobby() -> void:
	_clear_world_and_ui()
	if not DisplayServer.get_name().to_lower().contains("headless"):
		_menu_backdrop = MENU_BACKDROP_SCENE.instantiate() as MenuBackdrop3D
		world_root.add_child(_menu_backdrop)
	_current_lobby = LOBBY_SCENE.instantiate() as LobbyUI
	_current_lobby.start_match_requested.connect(_on_start_match_requested)
	_current_lobby.solo_match_requested.connect(_on_solo_match_requested)
	_current_lobby.story_mission_requested.connect(_on_story_mission_requested)
	ui_root.add_child(_current_lobby)
	AudioManager.play_music(&"menu", 1.0)
	_play_screen_fade()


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
	_current_match = MATCH_WORLD_SCENE.instantiate() as MatchWorld
	_current_match.selected_map_id = StringName(map_id_str)
	_current_match.story_mission_index = story_idx
	_current_match.return_to_lobby_requested.connect(_on_return_to_lobby)
	world_root.add_child(_current_match)
	AudioManager.play_music(&"combat", 1.2)
	_play_screen_fade()


func _on_return_to_lobby() -> void:
	NetworkManager.disconnect_game()
	_show_lobby()


func _on_server_disconnected() -> void:
	if _current_match != null:
		_show_lobby()


func _clear_world_and_ui() -> void:
	if _current_match != null:
		_current_match.queue_free()
		_current_match = null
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
