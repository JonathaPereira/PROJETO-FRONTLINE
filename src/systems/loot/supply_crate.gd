class_name SupplyCrate
extends Node3D
## Cápsula tática de suprimentos no mapa (Etapa 6): concede sucata individual e cura de HP
## ao soldado vivo que se aproximar (validação e coleta autoritativa no Host).

const PICKUP_RADIUS: float = 2.4

@export var exploration_only: bool = false

var scrap_amount: int = 45
var heal_amount: float = 35.0
var _collected: bool = false
var _spin_time: float = 0.0

@onready var crate_mesh: MeshInstance3D = get_node_or_null("VisualRoot/CrateMesh")
@onready var beacon_mesh: MeshInstance3D = get_node_or_null("VisualRoot/BeaconMesh")
@onready var server_sync: MultiplayerSynchronizer = get_node_or_null("ServerSync")


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.set_multiplayer_authority(1)
		var config := SceneReplicationConfig.new()
		config.add_property(^".:position")
		config.property_set_replication_mode(^".:position", SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = config


func _ready() -> void:
	add_to_group(&"supply_crates")
	if not DisplayServer.get_name().to_lower().contains("headless"):
		var v_root := get_node_or_null("VisualRoot") as Node3D
		if v_root != null:
			var crate_model := "res://assets/models/props/lootbox.glb" if ResourceLoader.exists("res://assets/models/props/lootbox.glb") else "res://assets/models/props/crate-medium.glb"
			var target_size := Vector3(1.35, 0.96, 1.35)
			var lift: float = 0.18
			if exploration_only:
				var toolbox: String = CircularLaboratoryBuilder.TOOLBOX_MODEL
				crate_model = toolbox if ResourceLoader.exists(toolbox) else "res://assets/models/environment/wooden_crate_01/wooden_crate_01_1k.gltf"
				target_size = Vector3(1.10, 0.58, 0.75)
				lift = 0.025
				if beacon_mesh != null:
					beacon_mesh.hide()
				var label := v_root.get_node_or_null("Label3D") as Label3D
				if label != null:
					label.text = "SUCATA"
					label.no_depth_test = false
					label.position.y = 0.86
			var fitted := AssetSwapHelper.attach_fitted_model(
				v_root,
				crate_model,
				target_size,
				true,
				0.0,
				lift
			)
			if fitted != null and crate_mesh != null:
				crate_mesh.visible = false


func _process(delta: float) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	_spin_time += delta
	if crate_mesh != null:
		crate_mesh.rotation.y += delta * 1.4
		crate_mesh.position.y = 0.55 + sin(_spin_time * 3.0) * 0.12
	if beacon_mesh != null:
		beacon_mesh.rotation.y -= delta * 0.8


func _physics_process(_delta: float) -> void:
	if not NetworkManager.is_host() or _collected:
		return

	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(&"players"):
		var player := node as PlayerSoldier
		if player == null or not is_instance_valid(player):
			continue
		if player.life_state != PlayerSoldier.LifeState.ALIVE:
			continue
		var dist: float = Vector2(player.global_position.x - global_position.x, player.global_position.z - global_position.z).length()
		if dist <= PICKUP_RADIUS:
			_collected = true
			var match_world := tree.get_first_node_in_group(&"match_world")
			if match_world != null and match_world.has_method("on_supply_crate_collected"):
				match_world.call("on_supply_crate_collected", self, player.peer_id)
			queue_free()
			return
