extends Node
## Gerenciador base de sessão ENetMultiplayerPeer (Host Autoritativo para 1 a 4 jogadores)
## e modo Solo offline via OfflineMultiplayerPeer.

signal peer_registered(peer_id: int)
signal peer_unregistered(peer_id: int)
signal lobby_peers_updated(peers: Dictionary)
signal peer_pings_updated(pings: Dictionary)
signal connection_succeeded
signal connection_failed
signal server_disconnected

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4
const PING_SAMPLE_INTERVAL: float = 0.75

var connected_peers: Dictionary = {} # peer_id -> {"peer_id": int, "name": String}
var peer_pings_ms: Dictionary = {} # peer_id -> int (-1 = desconhecido)
var local_player_name: String = "Soldado"
var local_primary_weapon_idx: int = 0
var is_network_session_active: bool = false
var local_ping_ms: int = 0
var local_jitter_ms: int = 0
var _ping_accum: float = 0.0
var _ping_seq: int = 0
var _ping_sent_msec: Dictionary = {} # seq -> int (ticks_msec)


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
	connected_peers[1] = {"peer_id": 1, "name": local_player_name, "primary_weapon": local_primary_weapon_idx}
	peer_pings_ms.clear()
	peer_pings_ms[1] = 0
	local_ping_ms = 0
	local_jitter_ms = 0
	_ping_accum = 0.0
	_ping_sent_msec.clear()
	peer_registered.emit(1)
	lobby_peers_updated.emit(connected_peers.duplicate(true))
	peer_pings_updated.emit(peer_pings_ms.duplicate(true))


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
	connected_peers[1] = {"peer_id": 1, "name": local_player_name, "primary_weapon": local_primary_weapon_idx}
	peer_pings_ms.clear()
	peer_pings_ms[1] = 0
	local_ping_ms = 0
	local_jitter_ms = 0
	_ping_accum = 0.0
	_ping_sent_msec.clear()
	peer_registered.emit(1)
	lobby_peers_updated.emit(connected_peers.duplicate(true))
	peer_pings_updated.emit(peer_pings_ms.duplicate(true))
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
	peer_pings_ms.clear()
	local_ping_ms = 0
	local_jitter_ms = 0
	_ping_accum = 0.0
	_ping_sent_msec.clear()
	lobby_peers_updated.emit({})
	peer_pings_updated.emit({})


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
		connected_peers[peer_id] = {"peer_id": peer_id, "name": "Soldado %d" % peer_id, "primary_weapon": 0}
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
	connected_peers[local_id] = {"peer_id": local_id, "name": local_player_name, "primary_weapon": local_primary_weapon_idx}
	_submit_player_name_rpc.rpc_id(1, local_player_name)
	_submit_player_loadout_rpc.rpc_id(1, local_primary_weapon_idx)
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
	var prev_weapon: int = int(connected_peers.get(sender_id, {}).get("primary_weapon", 0))
	connected_peers[sender_id] = {"peer_id": sender_id, "name": clean_name, "primary_weapon": prev_weapon}
	_sync_lobby_peers_rpc.rpc(connected_peers)


func set_local_primary_weapon(weapon_idx: int) -> void:
	local_primary_weapon_idx = clampi(weapon_idx, 0, 3)
	var my_id: int = get_local_peer_id()
	if is_host():
		if connected_peers.has(1):
			connected_peers[1]["primary_weapon"] = local_primary_weapon_idx
		if is_network_session_active and multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
			_sync_lobby_peers_rpc.rpc(connected_peers.duplicate(true))
		else:
			lobby_peers_updated.emit(connected_peers.duplicate(true))
	elif is_network_session_active and multiplayer.multiplayer_peer != null and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		if connected_peers.has(my_id):
			connected_peers[my_id]["primary_weapon"] = local_primary_weapon_idx
		_submit_player_loadout_rpc.rpc_id(1, local_primary_weapon_idx)


@rpc("any_peer", "call_remote", "reliable")
func _submit_player_loadout_rpc(weapon_idx: int) -> void:
	if not is_host():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 0:
		return
	var w_idx: int = clampi(weapon_idx, 0, 3)
	if not connected_peers.has(sender_id):
		connected_peers[sender_id] = {"peer_id": sender_id, "name": "Soldado %d" % sender_id, "primary_weapon": w_idx}
	else:
		connected_peers[sender_id]["primary_weapon"] = w_idx
	_sync_lobby_peers_rpc.rpc(connected_peers.duplicate(true))


func get_peer_primary_weapon(peer_id: int) -> int:
	if connected_peers.has(peer_id):
		return clampi(int(connected_peers[peer_id].get("primary_weapon", 0)), 0, 3)
	if peer_id == get_local_peer_id():
		return local_primary_weapon_idx
	return 0


@rpc("authority", "call_local", "reliable")
func _sync_lobby_peers_rpc(peers_snapshot: Dictionary) -> void:
	connected_peers = peers_snapshot.duplicate(true)
	for existing_pid: Variant in peer_pings_ms.keys().duplicate():
		if not connected_peers.has(existing_pid):
			peer_pings_ms.erase(existing_pid)
	for pid_v: Variant in connected_peers.keys():
		var pid: int = int(pid_v)
		if not peer_pings_ms.has(pid):
			peer_pings_ms[pid] = 0 if pid == 1 else -1
	lobby_peers_updated.emit(connected_peers)
	peer_pings_updated.emit(peer_pings_ms.duplicate(true))


func _process(delta: float) -> void:
	if not is_network_session_active:
		return
	if multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_ping_accum += delta
	if _ping_accum < PING_SAMPLE_INTERVAL:
		return
	_ping_accum = 0.0
	request_ping_probe()


func request_ping_probe() -> void:
	if not is_network_session_active or multiplayer.multiplayer_peer == null or multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		local_ping_ms = 0
		local_jitter_ms = 0
		peer_pings_ms = {get_local_peer_id(): 0}
		peer_pings_updated.emit(peer_pings_ms.duplicate(true))
		return
	if multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	if is_host():
		peer_pings_ms[1] = 0
		for pid_v: Variant in connected_peers.keys():
			var pid: int = int(pid_v)
			if not peer_pings_ms.has(pid):
				peer_pings_ms[pid] = -1
		_sync_peer_pings_rpc.rpc(peer_pings_ms.duplicate(true))
		return
	var my_id: int = get_local_peer_id()
	if my_id <= 1:
		return
	_ping_seq += 1
	_ping_sent_msec[_ping_seq] = Time.get_ticks_msec()
	if _ping_sent_msec.size() > 16:
		var keys: Array = _ping_sent_msec.keys()
		keys.sort()
		while _ping_sent_msec.size() > 16 and not keys.is_empty():
			_ping_sent_msec.erase(keys.pop_front())
	_ping_probe_rpc.rpc_id(1, _ping_seq)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _ping_probe_rpc(seq: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	if sender_id <= 1:
		return
	_ping_pong_rpc.rpc_id(sender_id, seq)


@rpc("authority", "call_remote", "unreliable_ordered")
func _ping_pong_rpc(seq: int) -> void:
	if not _ping_sent_msec.has(seq):
		return
	var sent_ms: int = int(_ping_sent_msec[seq])
	_ping_sent_msec.erase(seq)
	var rtt: int = maxi(1, Time.get_ticks_msec() - sent_ms)
	if local_ping_ms > 0:
		local_jitter_ms = absi(rtt - local_ping_ms)
	else:
		local_jitter_ms = 0
	local_ping_ms = rtt
	var my_id: int = get_local_peer_id()
	peer_pings_ms[my_id] = rtt
	peer_pings_updated.emit(peer_pings_ms.duplicate(true))
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer) and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_report_client_ping_rpc.rpc_id(1, rtt)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _report_client_ping_rpc(rtt_ms: int) -> void:
	if not multiplayer.is_server():
		return
	var sender_id: int = multiplayer.get_remote_sender_id()
	peer_pings_ms[sender_id] = clampi(rtt_ms, 0, 9999)
	peer_pings_ms[1] = 0
	_sync_peer_pings_rpc.rpc(peer_pings_ms.duplicate(true))


@rpc("authority", "call_local", "unreliable_ordered")
func _sync_peer_pings_rpc(pings_snapshot: Dictionary) -> void:
	peer_pings_ms = pings_snapshot.duplicate(true)
	var my_id: int = get_local_peer_id()
	if peer_pings_ms.has(my_id):
		var v: int = int(peer_pings_ms[my_id])
		if v >= 0:
			local_ping_ms = v
	peer_pings_updated.emit(peer_pings_ms.duplicate(true))


func get_peer_ping_ms(peer_id: int) -> int:
	if peer_id == 1:
		return 0
	return int(peer_pings_ms.get(peer_id, -1))


func get_local_ping_ms() -> int:
	if not is_network_session_active or is_host():
		return 0
	return local_ping_ms if local_ping_ms > 0 else -1


func get_ping_quality_label(ping_ms: int) -> String:
	if ping_ms < 0:
		return "--"
	if ping_ms <= 50:
		return "OTIMO"
	if ping_ms <= 100:
		return "BOM"
	if ping_ms <= 180:
		return "INSTAVEL"
	return "ALTO"


func get_ping_quality_color(ping_ms: int) -> Color:
	if ping_ms < 0:
		return Color(0.68, 0.73, 0.78, 1.0)
	if ping_ms <= 50:
		return Color(0.35, 0.90, 0.48, 1.0)
	if ping_ms <= 100:
		return Color(0.95, 0.78, 0.28, 1.0)
	return Color(0.95, 0.30, 0.25, 1.0)


func get_local_lan_ips() -> PackedStringArray:
	var prioritized: PackedStringArray = []
	var fallback: PackedStringArray = []
	for addr: String in IP.get_local_addresses():
		if not ("." in addr) or ":" in addr:
			continue
		if addr.begins_with("127.") or addr.begins_with("169.254."):
			continue
		if addr.begins_with("192.168.") or addr.begins_with("10.") or addr.begins_with("172."):
			if not (addr in prioritized):
				prioritized.append(addr)
		elif not (addr in fallback):
			fallback.append(addr)
	for extra: String in fallback:
		prioritized.append(extra)
	return prioritized
