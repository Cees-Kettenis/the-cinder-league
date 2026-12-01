extends Node
## Discovers LAN lobbies and carries the match protocol over verified secure WebSockets.

signal lobbies_changed
signal updated(state: Dictionary)
signal arena_opened(opening: Dictionary)
signal turn_resolved(result: Dictionary)
signal problem(message: String)
signal left(message: String)

const Match = preload("res://game/multiplayer/versus_match.gd")
const PORT := 37841
const DISCOVERY_PORT := 37842
const DISCOVER := "cinder-league-lan-1"
const DISCOVERY_INTERVAL := 10_000
const DISCOVERY_EXPIRY := 15_000
const CERT_NAME := "cinder-league.lan"
const CERT_FILE := "user://lan-host.crt"
const KEY_FILE := "user://lan-host.key"
const TRUST_FILE := "user://lan-trust.cfg"
const FRAME_LIMIT := 8192
const CONNECTION_TIME := 4000
const MAX_PENDING := 8
const SERVER := 1

var rules: Match
var lobbies := {}
var state := {}
var _host: Match
var host_address := ""
var _socket: WebSocketMultiplayerPeer
var _discovery := PacketPeerUDP.new()
var _lan_reply := PacketPeerUDP.new()
var _probes := {}
var _pending := {}
var _attempts := {}
var _attempt_window := 0
var _guest := 0
var _trust := ConfigFile.new()
var _host_cert := ""
var _lobby_name := ""
var _password_digest := PackedByteArray()
var _salt := PackedByteArray()
var _join_proof := {}
var _join_address := ""
var _join_fingerprint := ""
var _join_until := 0
var _discovery_at := 0
var _direct_address := ""
var _published_second := -1
var _stop_at := 0
var _last_opening := ""
var _received_turn := 0
var _setup_until := 0
var _guest_window := 0
var _guest_requests := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var catalog := Match.Data.new()
	var error := catalog.load_profile()
	if not error.is_empty():
		problem.emit(error)
		return
	rules = Match.new(catalog)
	_trust.load(TRUST_FILE)
	set_process(false)

func browse() -> void:
	if _discovery.is_bound():
		return
	lobbies.clear()
	if _discovery.bind(0, "0.0.0.0") != OK:
		problem.emit("Could not start LAN discovery.")
		return
	_discovery.set_broadcast_enabled(true)
	_discovery_at = 0
	set_process(true)
	lobbies_changed.emit()

func find_lobby(address: String) -> void:
	if not _local_address(address):
		problem.emit("Enter the host’s local network or VPN IPv4 address.")
		return
	browse()
	if _discovery.is_bound() and _host == null:
		_direct_address = address
		_query_lobby(address)

func refresh_lobbies() -> void:
	browse()
	if _discovery.is_bound() and _socket == null:
		_search_lobbies(Time.get_ticks_msec())

func _search_lobbies(now: int) -> void:
	_discovery_at = now + DISCOVERY_INTERVAL
	for address in ["255.255.255.255", "127.0.0.1"]:
		_query_lobby(address)
	if not _direct_address.is_empty():
		_query_lobby(_direct_address)

func _query_lobby(address: String) -> void:
	if _discovery.set_dest_address(address, DISCOVERY_PORT) == OK:
		_discovery.put_packet(DISCOVER.to_utf8_buffer())

func host(title: String, name: String, password: String, address: String) -> void:
	if rules == null or not Match.short_text(title, 36) or not Match.short_text(name, 24) or password.length() > 64:
		problem.emit("Enter a lobby name and player name.")
		return
	if not _local_address(address) or address not in IP.get_local_addresses():
		problem.emit("Choose a network address available on this computer.")
		return
	var identity := _host_identity()
	if identity.is_empty():
		problem.emit("Could not save the LAN host certificate.")
		return
	_reset()
	var peer := _new_peer()
	if peer.create_server(PORT, address, TLSOptions.server(identity.key, identity.cert)) != OK:
		problem.emit("Could not host on %s:%d." % [address, PORT])
		browse()
		return
	var use_broadcast := not _is_vpn_interface(address) and not address.begins_with("127.")
	# A wildcard UDP listener receives LAN broadcasts. Replies and gameplay use the selected address.
	var discovery_address := "0.0.0.0" if use_broadcast else address
	if _discovery.bind(DISCOVERY_PORT, discovery_address) != OK or (use_broadcast and _lan_reply.bind(0, address) != OK):
		peer.close()
		_discovery.close()
		_lan_reply.close()
		problem.emit("Could not open discovery on UDP port %d." % DISCOVERY_PORT)
		browse()
		return
	host_address = address
	_host_cert = FileAccess.get_file_as_string(CERT_FILE).strip_edges()
	_socket = peer
	_socket.peer_connected.connect(_peer_connected)
	_socket.peer_disconnected.connect(_peer_disconnected)
	_lobby_name = title
	_salt = Crypto.new().generate_random_bytes(32)
	_password_digest = _digest(password) if not password.is_empty() else PackedByteArray()
	_host = Match.new(rules.data)
	_host.names[0] = name
	set_process(true)
	_publish(Time.get_ticks_msec())

func join(address: String, name: String, password: String) -> void:
	if _socket != null or not lobbies.has(address) or not Match.short_text(name, 24) or password.length() > 64:
		return
	var lobby: Dictionary = lobbies[address]
	if lobby.get("changed", false):
		problem.emit("This host’s certificate changed.")
		return
	var certificate := X509Certificate.new()
	if certificate.load_from_string(lobby.cert) != OK:
		problem.emit("Invalid host certificate.")
		return
	_join_address = address
	_join_fingerprint = lobby.cert.sha256_text()
	var pinned: String = _trust.get_value("lan", address, "")
	if not pinned.is_empty() and pinned != _join_fingerprint:
		problem.emit("This host’s certificate changed.")
		return
	var peer := _connect_peer(address, certificate)
	if peer == null:
		problem.emit("Could not connect to the lobby.")
		return
	_socket = peer
	_join_until = Time.get_ticks_msec() + CONNECTION_TIME
	_join_proof = {"type": "join", "name": name, "password": password, "version": rules.compatibility}
	set_process(true)

func send(command: Dictionary) -> void:
	if _stop_at != 0:
		return
	if _host != null:
		_apply(0, command)
	elif _socket != null and not state.is_empty():
		_send(_socket, SERVER, command)

func leave_lobby() -> void:
	if _host != null:
		_close_host("The host left the lobby.")
		return
	if _socket != null:
		send({"type": "leave"})
		_socket.poll()
	_end("Left the lobby.")

func stop() -> void:
	_direct_address = ""
	_reset()

func _exit_tree() -> void:
	_reset()

func _reset() -> void:
	if _socket != null:
		_socket.close()
	_socket = null
	for probe in _probes.values():
		probe.peer.close()
	_probes.clear()
	_discovery.close()
	_lan_reply.close()
	lobbies.clear()
	state.clear()
	_pending.clear()
	_attempts.clear()
	_attempt_window = 0
	_guest = 0
	_host = null
	host_address = ""
	_password_digest.clear()
	_salt.clear()
	_join_proof.clear()
	_join_until = 0
	_stop_at = 0
	_last_opening = ""
	_received_turn = 0
	_setup_until = 0
	_published_second = -1
	_guest_window = 0
	_guest_requests = 0
	set_process(false)

func _host_identity() -> Dictionary:
	var cert := X509Certificate.new()
	var key := CryptoKey.new()
	if FileAccess.file_exists(KEY_FILE) and FileAccess.file_exists(CERT_FILE):
		if key.load(KEY_FILE) == OK and cert.load(CERT_FILE) == OK:
			return {"key": key, "cert": cert}
		return {}
	var crypto := Crypto.new()
	key = crypto.generate_rsa(2048)
	cert = crypto.generate_self_signed_certificate(key, "CN=" + CERT_NAME)
	if key == null or cert == null or key.save(KEY_FILE) != OK:
		return {}
	if OS.get_name() in ["Linux", "macOS", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]:
		if FileAccess.set_unix_permissions(KEY_FILE, FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER) != OK:
			DirAccess.remove_absolute(KEY_FILE)
			return {}
	if cert.save(CERT_FILE) != OK:
		DirAccess.remove_absolute(KEY_FILE)
		return {}
	return {"key": key, "cert": cert}

func _new_peer() -> WebSocketMultiplayerPeer:
	var peer := WebSocketMultiplayerPeer.new()
	peer.handshake_timeout = CONNECTION_TIME / 1000.0
	peer.max_queued_packets = 24
	peer.inbound_buffer_size = FRAME_LIMIT * 2
	peer.outbound_buffer_size = FRAME_LIMIT * 2
	peer.supported_protocols = PackedStringArray([DISCOVER])
	return peer

func _connect_peer(address: String, cert: X509Certificate) -> WebSocketMultiplayerPeer:
	var peer := _new_peer()
	if peer.create_client("wss://%s:%d" % [address, PORT], TLSOptions.client(cert, CERT_NAME)) != OK:
		return null
	return peer

static func _local_address(address: String) -> bool:
	if not address.is_valid_ip_address() or address.contains(":"):
		return false
	var parts := address.split(".")
	var first := int(parts[0])
	var second := int(parts[1])
	return (first in [10, 127] or (first == 192 and second == 168)
		or (first == 172 and second >= 16 and second <= 31) or (first == 169 and second == 254)
		or _shared_address(address))

static func _shared_address(address: String) -> bool:
	var parts := address.split(".")
	return parts.size() == 4 and parts[0] == "100" and int(parts[1]) >= 64 and int(parts[1]) < 128

static func host_interfaces() -> Array[Dictionary]:
	var local: Array[Dictionary] = []
	var vpn: Array[Dictionary] = []
	for interface: Dictionary in IP.get_local_interfaces():
		var adapter: String = interface.get("friendly", "")
		if adapter.is_empty():
			adapter = interface.name
		var name_key: String = (str(interface.name) + " " + adapter).to_lower()
		if name_key.begins_with("br-") or name_key.begins_with("veth") or "docker" in name_key:
			continue
		for address: String in interface.addresses:
			if not _local_address(address) or address.begins_with("127."):
				continue
			var via_vpn := _shared_address(address) or _vpn_adapter(name_key)
			var label := "Local network" if not via_vpn else ("Tailscale" if "tailscale" in name_key else "VPN")
			var options := vpn if via_vpn else local
			options.append({"address": address, "label": "%s · %s · %s" % [label, adapter, address], "vpn": via_vpn})
	local.append_array(vpn)
	return local

static func _vpn_adapter(name_key: String) -> bool:
	for name in ["tailscale", "wireguard", "vpn", "zerotier", "netbird"]:
		if name in name_key:
			return true
	for prefix in ["tun", "tap", "utun", "wg"]:
		if name_key.begins_with(prefix):
			return true
	return false

static func _is_vpn_interface(address: String) -> bool:
	for interface in host_interfaces():
		if interface.address == address:
			return interface.vpn
	return _shared_address(address)

func _host_accepts(address: String) -> bool:
	# Keep the shared Tailscale address range on explicitly selected shared-address lobbies.
	return _local_address(address) and _shared_address(host_address) == _shared_address(address)

func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _stop_at != 0 and now >= _stop_at:
		_end("Lobby closed.")
		return
	if _discovery.is_bound():
		_poll_discovery(now)
	_poll_probes(now)
	if _socket != null:
		var peer := _socket
		peer.poll()
		if _socket == peer:
			if _host != null:
				_poll_host(now)
			else:
				_poll_guest(now)

func _poll_discovery(now: int) -> void:
	if _host == null and _socket == null:
		if now >= _discovery_at:
			_search_lobbies(now)
		for address in lobbies.keys():
			if now - int(lobbies[address].seen) > DISCOVERY_EXPIRY:
				lobbies.erase(address)
				lobbies_changed.emit()
	for index in mini(_discovery.get_available_packet_count(), 12):
		var packet := _discovery.get_packet()
		var address := _discovery.get_packet_ip()
		if not _local_address(address) or packet.size() > 2048:
			continue
		if _host != null:
			if _guest == 0 and _stop_at == 0 and _host_accepts(address) and packet == DISCOVER.to_utf8_buffer():
				var reply := _lan_reply if _lan_reply.is_bound() else _discovery
				if reply.set_dest_address(address, _discovery.get_packet_port()) == OK:
					reply.put_packet(_host_cert.to_utf8_buffer())
		elif _socket == null:
			_discover_lobby(address, packet, now)

func _discover_lobby(address: String, packet: PackedByteArray, now: int) -> void:
	if _probes.has(address) or _probes.size() >= MAX_PENDING or packet.find(0) >= 0:
		return
	var pem := packet.get_string_from_utf8().strip_edges()
	if (not pem.begins_with("-----BEGIN CERTIFICATE-----") or not pem.ends_with("-----END CERTIFICATE-----")
			or pem.count("-----BEGIN CERTIFICATE-----") != 1):
		return
	var certificate := X509Certificate.new()
	if certificate.load_from_string(pem) != OK:
		return
	var pinned: String = _trust.get_value("lan", address, "")
	if not pinned.is_empty() and pinned != pem.sha256_text():
		lobbies[address] = {"name": "Known LAN host", "locked": false, "changed": true, "seen": now}
		lobbies_changed.emit()
		return
	var peer := _connect_peer(address, certificate)
	if peer != null:
		_probes[address] = {"peer": peer, "cert": pem, "until": now + CONNECTION_TIME, "sent": false}

func _poll_probes(now: int) -> void:
	for address in _probes.keys():
		var probe: Dictionary = _probes[address]
		var peer: WebSocketMultiplayerPeer = probe.peer
		peer.poll()
		var status := peer.get_connection_status()
		if status == MultiplayerPeer.CONNECTION_CONNECTED and not probe.sent:
			probe.sent = true
			_send(peer, SERVER, {"type": "info"})
		if peer.get_available_packet_count() > 0:
			var reply := _receive(peer)
			if (reply.size() == 4 and reply.get("type") == "info" and Match.short_text(reply.get("name"), 36)
					and reply.get("locked") is bool and reply.get("open") is bool):
				if reply.open:
					lobbies[address] = {"name": reply.name, "locked": reply.locked, "cert": probe.cert, "seen": now}
				else:
					lobbies.erase(address)
				lobbies_changed.emit()
			peer.close()
			_probes.erase(address)
		elif now >= probe.until or status == MultiplayerPeer.CONNECTION_DISCONNECTED:
			peer.close()
			_probes.erase(address)

func _peer_connected(id: int) -> void:
	if not _host_accepts(_socket.get_peer_address(id)) or _pending.size() >= MAX_PENDING or _stop_at != 0:
		_socket.disconnect_peer(id)
		return
	_pending[id] = Time.get_ticks_msec() + CONNECTION_TIME

func _peer_disconnected(id: int) -> void:
	_pending.erase(id)
	if id == _guest and _stop_at == 0:
		_end("The other player disconnected.")

func _digest(password: String) -> PackedByteArray:
	return Crypto.new().hmac_digest(HashingContext.HASH_SHA256, _salt, password.to_utf8_buffer())

func _poll_host(now: int) -> void:
	if now - _attempt_window > 10_000:
		_attempt_window = now
		_attempts.clear()
	for id in _pending.keys():
		if now >= _pending[id]:
			_pending.erase(id)
			_socket.disconnect_peer(id)
	for index in mini(_socket.get_available_packet_count(), 12):
		var id := _socket.get_packet_peer()
		var command := _receive(_socket)
		if _stop_at != 0:
			continue
		if id == _guest:
			if now - _guest_window >= 1000:
				_guest_window = now
				_guest_requests = 0
			_guest_requests += 1
			if _guest_requests > 20:
				_close_host("The connection was closed after too many requests.")
				return
			_apply(1, command)
		elif _pending.has(id):
			_admit(id, command)
		if _socket == null:
			return
	if _stop_at != 0:
		return
	if _setup_until != 0 and _host.phase == Match.Phase.SETUP and _host.deadline == 0 and now >= _setup_until:
		_close_host("The other player did not finish loading.")
		return
	if _host.tick(now):
		if _host.phase == Match.Phase.CLOSED:
			_close_host("The lobby timed out.")
		else:
			_publish(now)
	elif _host.deadline > 0 and ceili((_host.deadline - now) / 1000.0) != _published_second:
		_publish(now)

func _admit(id: int, command: Dictionary) -> void:
	if command.size() == 1 and command.get("type") == "info":
		_send(_socket, id, {"type": "info", "name": _lobby_name, "locked": not _password_digest.is_empty(), "open": _guest == 0})
		return
	if (command.get("type") != "join" or command.size() != 4 or not Match.short_text(command.get("name"), 24)
			or not command.get("password") is String or command.password.length() > 64):
		_socket.disconnect_peer(id)
		return
	var address := _socket.get_peer_address(id)
	var attempts := int(_attempts.get(address, 0))
	var message := ""
	if attempts >= 5 or _attempts.size() >= 64 and not _attempts.has(address):
		message = "Too many join attempts. Wait a moment."
	elif _guest != 0:
		message = "This lobby is full."
	elif command.get("version") != rules.compatibility:
		message = "This lobby uses different game rules or a different version."
	else:
		if not _password_digest.is_empty() and not Crypto.new().constant_time_compare(_password_digest, _digest(command.password)):
			_attempts[address] = attempts + 1
			message = "Incorrect lobby password."
	if not message.is_empty():
		_send(_socket, id, {"type": "error", "message": message})
		return
	_pending.erase(id)
	_guest = id
	_host.names[1] = command.name
	_socket.get_peer(id).heartbeat_interval = 5.0
	_publish(Time.get_ticks_msec())

func _poll_guest(now: int) -> void:
	var status := _socket.get_connection_status()
	if status == MultiplayerPeer.CONNECTION_DISCONNECTED or (_join_until != 0 and now >= _join_until):
		_end("Could not establish or keep the secure LAN connection.")
		return
	if status == MultiplayerPeer.CONNECTION_CONNECTED and not _join_proof.is_empty():
		# Godot has already verified proof of the private key through TLS.
		_trust.set_value("lan", _join_address, _join_fingerprint)
		if _trust.save(TRUST_FILE) != OK:
			_end("Could not remember this host’s certificate.")
			return
		_send(_socket, SERVER, _join_proof)
		_join_proof.clear()
	for index in mini(_socket.get_available_packet_count(), 12):
		var command := _receive(_socket)
		match command.get("type"):
			"error", "closed":
				if command.size() != 2 or not Match.short_text(command.get("message"), 180):
					_end("Invalid lobby response.")
					return
				if state.is_empty() or command.type == "closed":
					_end(command.message)
					return
				problem.emit(command.message)
			"state":
				var next: Variant = command.get("state")
				if command.size() != 2 or not _valid_state(next):
					_end("Invalid lobby state.")
					return
				if next.match != state.get("match", ""):
					_received_turn = 0
				_join_until = 0
				state = next
				updated.emit(state)
			"arena":
				if (not command.get("opening") is Dictionary or command.size() != 2 or rules.make_view(command.opening) == null
						or state.get("phase") != Match.Phase.SETUP or command.opening.match != state.get("match")
						or command.opening.match == _last_opening):
					_end("Invalid fight setup.")
					return
				_last_opening = command.opening.match
				arena_opened.emit(command.opening)
			"turn":
				var result: Variant = command.get("result")
				if (command.size() != 2 or not result is Dictionary or result.size() != 5
						or result.get("match") != state.get("match") or state.get("phase") != Match.Phase.FIGHT
						or result.get("turn") != _received_turn + 1
						or not Match.whole(result.get("turn"), 1, int(rules.data.rules.turn_limit))
						or not Match.whole(result.get("seed"), 0, 0xffffffff)
						or not Match.short_text(result.get("action"), 24) or not Match.short_text(result.get("check"), 64)):
					_end("Invalid turn result.")
					return
				_received_turn = int(result.turn)
				turn_resolved.emit(result)
			_:
				_end("Unknown lobby response.")
				return
		if _socket == null:
			return

func _valid_state(value: Variant) -> bool:
	if not value is Dictionary or value.size() != 12 or value.get("seat") != 1:
		return false
	if (not Match.whole(value.get("phase"), Match.Phase.LOBBY, Match.Phase.RESULT)
			or not Match.whole(value.get("seconds"), 0, 120) or not Match.whole(value.get("winner"), -2, 1)
			or not Match.whole(value.get("turn"), 0, int(rules.data.rules.turn_limit))
			or not Match.whole(value.get("first"), -1, 1)):
		return false
	if (value.first == -1) != (value.phase < Match.Phase.FIGHT):
		return false
	for field in ["names", "ready", "votes"]:
		if not value.get(field) is Array or value[field].size() != 2:
			return false
	for index in 2:
		if not Match.short_text(value.names[index], 24) or not value.ready[index] is bool or not value.votes[index] is bool:
			return false
	if value.get("match") != "" and not Match.short_text(value.get("match"), 32):
		return false
	if value.get("token") != "" and not Match.short_text(value.get("token"), 32):
		return false
	if not _valid_transition(value):
		return false
	return value.get("build") is Dictionary and (
		(value.phase == Match.Phase.LOBBY and value.build.is_empty()) or rules.build_error(value.build).is_empty())

func _valid_transition(next: Dictionary) -> bool:
	if state.is_empty():
		return next.phase == Match.Phase.LOBBY and next.match.is_empty() and next.turn == 0
	if next.names != state.names:
		return false
	if next.match != state.match:
		return (int(state.phase) in [Match.Phase.LOBBY, Match.Phase.RESULT] and next.phase == Match.Phase.SETUP
			and not next.match.is_empty() and next.turn == 0)
	if next.turn != _received_turn:
		return false
	if state.first >= 0 and next.first != state.first:
		return false
	if next.phase == state.phase:
		return true
	return ((state.phase == Match.Phase.SETUP and next.phase == Match.Phase.TOSS and _last_opening == next.match)
		or (state.phase == Match.Phase.TOSS and next.phase == Match.Phase.FIGHT)
		or (state.phase == Match.Phase.FIGHT and next.phase == Match.Phase.RESULT))

func _apply(seat: int, command: Dictionary) -> void:
	var now := Time.get_ticks_msec()
	var previous := _host.phase
	var result := _host.request(seat, command, now)
	if result.has("error"):
		if seat == 0:
			problem.emit(result.error)
		else:
			_send(_socket, _guest, {"type": "error", "message": result.error})
		return
	if _host.phase == Match.Phase.CLOSED:
		_close_host("The other player left the lobby." if seat == 1 else "The host closed the lobby.")
		return
	if previous != Match.Phase.SETUP and _host.phase == Match.Phase.SETUP:
		_setup_until = now + 15_000
	if result.has("action"):
		_send(_socket, _guest, {"type": "turn", "result": result})
		turn_resolved.emit(result)
	_publish(now)

func _publish(now: int) -> void:
	if _host.phase == Match.Phase.TOSS and _last_opening != _host.match_id:
		var opening := _host.opening()
		_last_opening = _host.match_id
		_send(_socket, _guest, {"type": "arena", "opening": opening})
		arena_opened.emit(opening)
	state = _host.snapshot(0, now)
	_published_second = state.seconds
	if _guest != 0:
		_send(_socket, _guest, {"type": "state", "state": _host.snapshot(1, now)})
	updated.emit(state)

func _close_host(message: String) -> void:
	if _guest != 0:
		_send(_socket, _guest, {"type": "closed", "message": message})
	# Give the socket a poll to flush the final message before closing it.
	_stop_at = Time.get_ticks_msec() + 200

func _end(message: String) -> void:
	_reset()
	browse()
	left.emit(message)

func _send(peer: WebSocketMultiplayerPeer, id: int, command: Dictionary) -> void:
	if peer == null or id == 0:
		return
	var packet := JSON.stringify(command).to_utf8_buffer()
	if packet.size() <= FRAME_LIMIT:
		peer.set_target_peer(id)
		peer.put_packet(packet)

func _receive(peer: WebSocketMultiplayerPeer) -> Dictionary:
	var packet := peer.get_packet()
	if packet.size() > FRAME_LIMIT or packet.find(0) >= 0:
		return {}
	var decoded: Variant = JSON.parse_string(packet.get_string_from_utf8())
	return decoded if decoded is Dictionary else {}
