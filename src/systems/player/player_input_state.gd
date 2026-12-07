class_name PlayerInputState
extends Node
## Armazena e replica exclusivamente o estado de entrada do jogador dono (peer_id).
## Mantém a simulação física e de combate 100% autoritativa no Host (Peer 1).

var move_input: Vector2 = Vector2.ZERO
var aim_at_enemy: bool = false
var aim_world_pos: Vector3 = Vector3.FORWARD
var is_firing: bool = false
var reload_pressed: bool = false
var dash_pressed: bool = false
var sprint_pressed: bool = false
var crouch_pressed: bool = false
var jump_sequence: int = 0
var jump_held: bool = false
var swim_look_pitch: float = 0.0
var interact_held: bool = false
var selected_weapon_index: int = 0
var equip_1_pressed: bool = false
var equip_2_pressed: bool = false
var is_fps_aim: bool = false
var is_ads: bool = false

var _use_simulated_input: bool = false

@onready var input_sync: MultiplayerSynchronizer = $InputSync


func configure_authority(owner_peer_id: int) -> void:
	set_multiplayer_authority(owner_peer_id)
	if input_sync == null:
		input_sync = get_node_or_null("InputSync")
	if input_sync != null:
		input_sync.set_multiplayer_authority(owner_peer_id)
		var config := SceneReplicationConfig.new()
		for prop: NodePath in [
			^".:move_input",
			^".:aim_world_pos",
			^".:aim_at_enemy",
			^".:swim_look_pitch",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		for prop: NodePath in [
			^".:is_firing",
			^".:reload_pressed",
			^".:dash_pressed",
			^".:sprint_pressed",
			^".:crouch_pressed",
			^".:jump_sequence",
			^".:jump_held",
			^".:interact_held",
			^".:selected_weapon_index",
			^".:equip_1_pressed",
			^".:equip_2_pressed",
			^".:is_fps_aim",
			^".:is_ads",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		input_sync.replication_config = config


func set_simulated_input(
	sim_move: Vector2,
	sim_aim_world: Vector3,
	sim_fire: bool = false,
	sim_reload: bool = false,
	sim_dash: bool = false,
	sim_interact: bool = false,
	sim_weapon_idx: int = -1,
	sim_equip_1: bool = false,
	sim_equip_2: bool = false,
	sim_fps_aim: bool = false,
	sim_ads: bool = false,
	sim_sprint: bool = false,
	sim_jump: bool = false,
	sim_crouch: bool = false
) -> void:
	_use_simulated_input = true
	move_input = sim_move.limit_length(1.0)
	aim_world_pos = sim_aim_world
	aim_at_enemy = false
	is_firing = sim_fire
	reload_pressed = sim_reload
	dash_pressed = sim_dash
	sprint_pressed = sim_sprint
	crouch_pressed = sim_crouch
	if sim_jump:
		jump_sequence += 1
	interact_held = sim_interact
	if sim_weapon_idx >= 0:
		selected_weapon_index = sim_weapon_idx
	equip_1_pressed = sim_equip_1
	equip_2_pressed = sim_equip_2
	is_fps_aim = sim_fps_aim
	is_ads = sim_ads


func clear_simulated_input() -> void:
	_use_simulated_input = false


func is_using_simulated_input() -> bool:
	return _use_simulated_input
