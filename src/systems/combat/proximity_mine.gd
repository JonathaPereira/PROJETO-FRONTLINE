class_name ProximityMine
extends Node3D
## Mina de Proximidade Portátil (Slot 2 de equipamento - DEC-010).
## Armada no Host após 0.5s, detona quando inimigos entram no raio de gatilho.

const TRIGGER_RADIUS: float = 2.6
const ARM_DELAY: float = 0.5

var owner_peer_id: int = 1
var effect_radius: float = 4.5
var effect_power: float = 115.0
var armed: bool = false

var _arm_timer: float = ARM_DELAY
var _detonated: bool = false

@onready var led_mesh: MeshInstance3D = $LedMesh
@onready var server_sync: MultiplayerSynchronizer = $ServerSync


func _enter_tree() -> void:
	set_multiplayer_authority(1)
	var sync := get_node_or_null("ServerSync") as MultiplayerSynchronizer
	if sync != null:
		sync.set_multiplayer_authority(1)
		var config := SceneReplicationConfig.new()
		for prop: NodePath in [
			^".:owner_peer_id",
			^".:armed",
			^".:effect_radius",
		]:
			config.add_property(prop)
			config.property_set_replication_mode(prop, SceneReplicationConfig.REPLICATION_MODE_ON_CHANGE)
		sync.replication_config = config


func setup_mine(p_owner_peer_id: int, p_radius: float, p_power: float) -> void:
	owner_peer_id = p_owner_peer_id
	effect_radius = p_radius
	effect_power = p_power


func _process(_delta: float) -> void:
	if led_mesh != null:
		var mat := led_mesh.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color = Color(1.0, 0.25, 0.20) if armed else Color(1.0, 0.85, 0.25)


func _physics_process(delta: float) -> void:
	if not NetworkManager.is_host() or _detonated:
		return

	if not armed:
		_arm_timer -= delta
		if _arm_timer <= 0.0:
			armed = true
		return

	for node: Node in get_tree().get_nodes_in_group(&"enemies"):
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var dist: float = Vector2(enemy.global_position.x - global_position.x, enemy.global_position.z - global_position.z).length()
		if dist <= TRIGGER_RADIUS:
			_detonate()
			return


func _detonate() -> void:
	if _detonated:
		return
	_detonated = true

	var targets: Array[Node] = get_tree().get_nodes_in_group(&"enemies").duplicate()
	for node: Node in targets:
		var enemy := node as Node3D
		if enemy == null or not is_instance_valid(enemy):
			continue
		var dist: float = Vector2(enemy.global_position.x - global_position.x, enemy.global_position.z - global_position.z).length()
		if dist <= effect_radius and enemy.has_method("apply_damage"):
			enemy.call("apply_damage", effect_power, owner_peer_id, &"equipment")

	_spawn_explosion_rpc.rpc(global_position, effect_radius)
	queue_free()


@rpc("authority", "call_local", "unreliable")
func _spawn_explosion_rpc(pos: Vector3, radius: float) -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		return
	var parent_node: Node = get_parent()
	if parent_node != null:
		var vfx := ExplosionVFX.new()
		parent_node.add_child(vfx)
		vfx.setup(pos, radius, Color(1.0, 0.38, 0.15, 0.72))
