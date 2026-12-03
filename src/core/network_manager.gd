extends Node
## Gerenciador base de sessão ENetMultiplayerPeer (Host Autoritativo para 1 a 4 jogadores)
## e modo Solo offline via OfflineMultiplayerPeer.

signal peer_registered(peer_id: int)
signal peer_unregistered(peer_id: int)
signal lobby_peers_updated(peers: Dictionary)
signal connection_succeeded
signal connection_failed
signal server_disconnected

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4

var connected_peers: Dictionary = {} # peer_id -> {"peer_id": int, "name": String}
var local_player_name: String = "Soldado"
var is_network_session_active: bool = false


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func start_solo_game(player_name: String = "") -> void:
	disconnect_game()
	if not player_name.strip_edges().is_empty():
		local_player_name = player_name.strip_edges()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_network_session_active = false
	connected_peers[1] = {"peer_id": 1, "name": local_player_name}
	peer_registered.emit(1)
	lobby_peers_updated.emit(connected_peers.duplicate(true))


func host_game(port: int = DEFAULT_PORT, max_players: int = MAX_PLAYERS, host_name: String = "") -> Error:
	disconnect_game()
	if not host_name.strip_edges().is_empty():
		local_player_name = host_name.strip_edges()
	var peer := ENetMultiplayerPeer.new()
	var max_clients: int = clampi(max_players - 1, 1, MAX_PLAYERS - 1)
	var err: Error = peer.create_server(port, max_clients)
	if err != OK:
		return err

	multiplayer.multiplayer_peer = peer
	is_network_session_active = true
	connected_peers[1] = {"peer_id": 1, "name": local_player_name}
	peer_registered.emit(1)
	lobby_peers_updated.emit(connected_peers.duplicate(true))
	return OK


func join_game(address: String, port: int = DEFAULT_PORT, client_name: String = "") -> Error:
	disconnect_game()
	if not client_name.strip_edges().is_empty():
		local_player_name = client_name.strip_edges()
	var peer := ENetMultiplayerPeer.new()
	var err: Error = peer.create_client(address, port)
	if err != OK:
		return err

	multiplayer.multiplayer_peer = peer
	is_network_session_active = true
	return OK


func disconnect_game() -> void:
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	is_network_session_active = false
	connected_peers.clear()
	lobby_peers_updated.emit({})


func is_host() -> bool:
	return multiplayer.multiplayer_peer == null or multiplayer.is_server()


func get_local_peer_id() -> int:
	if multiplayer.multiplayer_peer == null:
		return 1
	return multiplayer.get_unique_id()


func get_player_name(peer_id: int) -> String:
	if connected_peers.has(peer_id):
		var info: Dictionary = connected_peers[peer_id]
		var pname: String = str(info.get("name", ""))
		if not pname.is_empty():
			return pname
	return "Soldado %d" % peer_id


func _on_peer_connected(peer_id: int) -> void:
	if is_host():
		connected_peers[peer_id] = {"peer_id": peer_id, "name": "Soldado %d" % peer_id}
		peer_registered.emit(peer_id)
		_sync_lobby_peers_rpc.rpc(connected_peers)


func _on_peer_disconnected(peer_id: int) -> void:
	connected_peers.erase(peer_id)
	peer_unregistered.emit(peer_id)
	if is_host():
		call_deferred("_broadcast_lobby_peers_deferred")
	else:
		lobby_peers_updated.emit(connected_peers.duplicate(true))


func _broadcast_lobby_peers_deferred() -> void:
	if not is_host() or not is_network_session_active:
		return
	_sync_lobby_peers_rpc.rpc_id(1, connected_peers)
	for pid_v: Variant in connected_peers.keys():
		var pid: int = int(pid_v)
		if pid != 1 and is_peer_ready(pid):
			_sync_lobby_peers_rpc.rpc_id(pid, connected_peers)


func is_peer_ready(peer_id: int) -> bool:
	if peer_id == 1:
		return true
	if not is_network_session_active or not (peer_id in multiplayer.get_peers()):
		return false
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		var p_peer: ENetPacketPeer = enet.get_peer(peer_id)
		if p_peer == null or p_peer.get_state() != ENetPacketPeer.STATE_CONNECTED:
			return false
	return true


func _on_connected_to_server() -> void:
	var local_id: int = get_local_peer_id()
	connected_peers[local_id] = {"peer_id": local_id, "name": local_player_name}
	_submit_player_name_rpc.rpc_id(1, local_player_name)
	connection_succeeded.emit()


func _on_connection_failed() -> void:
	disconnect_game()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	disconnect_game()
	server_disconnected.emit()


@rpc("any_peer", "reliable")
func _submit_player_name_rpc(p_name: String) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		return
	var clean_name: String = p_name.strip_edges()
	if clean_name.is_empty():
		clean_name = "Soldado %d" % sender_id
	connected_peers[sender_id] = {"peer_id": sender_id, "name": clean_name}
	_sync_lobby_peers_rpc.rpc(connected_peers)


@rpc("authority", "call_local", "reliable")
func _sync_lobby_peers_rpc(peers_snapshot: Dictionary) -> void:
	connected_peers = peers_snapshot.duplicate(true)
	lobby_peers_updated.emit(connected_peers)
