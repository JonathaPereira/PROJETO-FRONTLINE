class_name StoryRelay
extends Node3D
## Terminal / Relé de Comunicação interativo das missões do Modo História (Etapa 10).
## O jogador vivo segura [E] / [Y] por 2.0s próximo ao terminal para ativar o link orbital.

signal relay_activated(relay_node: StoryRelay, peer_id: int)

const INTERACT_RADIUS: float = 3.6
const ACTIVATION_TIME: float = 2.0
const REWARD_SCRAP: int = 40

var is_activated: bool = false
var activation_progress: float = 0.0
var relay_index: int = 1

var _hp_bar: WorldHPBar = null
var _beacon_light: OmniLight3D = null
var _beacon_mesh: MeshInstance3D = null
var _label_3d: Label3D = null


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.set_multiplayer_authority(1)
		var cfg := SceneReplicationConfig.new()
		cfg.add_property(^".:position")
		cfg.property_set_replication_mode(^".:position", SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		cfg.add_property(^".:is_activated")
		cfg.property_set_replication_mode(^".:is_activated", SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		cfg.add_property(^".:activation_progress")
		cfg.property_set_replication_mode(^".:activation_progress", SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
		sync.replication_config = cfg


func _ready() -> void:
	add_to_group(&"story_relays")
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var vis := get_node_or_null("VisualRoot") as Node3D
		if vis != null:
			AssetSwapHelper.attach_fitted_model(vis, "res://assets/models/environment/relay_terminal.glb", Vector3(1.8, 1.5, 1.8), true, 0.0, 0.0, true)
		_beacon_mesh = get_node_or_null("BeaconOrb") as MeshInstance3D
		_beacon_light = get_node_or_null("BeaconLight") as OmniLight3D

		_hp_bar = WorldHPBar.new()
		_hp_bar.position = Vector3(0.0, 2.3, 0.0)
		add_child(_hp_bar)
		_hp_bar.setup(1.8, Color(1.0, 0.74, 0.16))

		_label_3d = Label3D.new()
		_label_3d.position = Vector3(0.0, 2.75, 0.0)
		_label_3d.pixel_size = 0.009
		_label_3d.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label_3d.no_depth_test = true
		_label_3d.font_size = 20
		_label_3d.text = "RELÉ DE LINK"
		add_child(_label_3d)


func _process(_delta: float) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var col: Color = Color(0.18, 0.90, 1.0) if is_activated else Color(1.0, 0.72, 0.16)
	if _beacon_light != null:
		_beacon_light.light_color = col
		_beacon_light.light_energy = 2.4
	if _beacon_mesh != null and _beacon_mesh.material_override is StandardMaterial3D:
		var m := _beacon_mesh.material_override as StandardMaterial3D
		m.albedo_color = col
		m.emission = col
	if _hp_bar != null:
		_hp_bar.update_ratio(1.0 if is_activated else clampf(activation_progress, 0.05, 1.0), not is_activated, col)
	if _label_3d != null:
		_label_3d.text = "RELÉ ATIVO" if is_activated else ("ATIVANDO %d%%" % roundi(activation_progress * 100.0) if activation_progress > 0.02 else "RELÉ DE LINK")
		_label_3d.modulate = col


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_host() or is_activated:
		return

	var activator: PlayerSoldier = null
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(&"players"):
		var p := node as PlayerSoldier
		if p == null or p.life_state != PlayerSoldier.LifeState.ALIVE or p.input_state == null:
			continue
		if not p.input_state.interact_held:
			continue
		if (
			Vector2(p.global_position.x - global_position.x, p.global_position.z - global_position.z).length() <= INTERACT_RADIUS
			and absf(p.global_position.y - global_position.y) <= 1.8
		):
			activator = p
			break

	if activator != null:
		activation_progress = minf(1.0, activation_progress + delta / ACTIVATION_TIME)
		if activation_progress >= 1.0:
			is_activated = true
			relay_activated.emit(self, activator.peer_id)
	else:
		activation_progress = maxf(0.0, activation_progress - delta * 0.6)
