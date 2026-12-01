extends SceneTree
## Exercise the same title-screen flow and TLS transport used by two desktop players.

const Game = preload("res://game/screens/cinder_league.tscn")
const Match = preload("res://game/multiplayer/versus_match.gd")
var _failure := ""
var _rejection := ""
var ip_address := "127.0.0.1"
var host: Control
var guest: Control

func _initialize() -> void:
	run.call_deferred()

func wait_for(condition: Callable, message: String) -> bool:
	var until := Time.get_ticks_msec() + 8000
	while not condition.call() and Time.get_ticks_msec() < until:
		await process_frame
	if not condition.call():
		return fail(message)
	return true

func fail(message: String) -> bool:
	printerr(message)
	if is_instance_valid(host) and is_instance_valid(guest):
		printerr("Host phase %s, guest phase %s. Last disconnect: %s"
			% [host.lan.state.get("phase", -1), guest.lan.state.get("phase", -1), _failure])
	quit(1)
	return false

func run() -> void:
	Engine.time_scale = 20.0
	var test_address := OS.get_environment("CINDER_LAN_TEST_ADDRESS")
	if not test_address.is_empty():
		ip_address = test_address
	host = Game.instantiate()
	guest = Game.instantiate()
	root.add_child(host)
	root.add_child(guest)
	host.sound.enabled = false
	guest.sound.enabled = false
	host._show_multiplayer()
	guest._show_multiplayer()
	guest.lan.left.connect(func(message: String) -> void: _failure = message)
	guest.lan.problem.connect(func(message: String) -> void: _rejection = message)
	if not _check_build_rules():
		return
	if not _start_host("TLS playtest", "friends only"):
		return
	if not test_address.is_empty():
		guest.lan.find_lobby(ip_address)
	if not await wait_for(func() -> bool: return guest.lan.lobbies.has(ip_address), "Guest could not discover the TLS lobby."):
		return
	if not guest.lan.lobbies[ip_address].locked:
		fail("Guest should see the lock status.")
		return
	guest.lan._trust.set_value("lan", ip_address, "old certificate fingerprint")
	guest.lan.join(ip_address, "Guest", "friends only")
	if _rejection != "This host’s certificate changed." or guest.lan._socket != null:
		fail("A changed certificate should be blocked before attempting the connection.")
		return
	guest.lan._trust.erase_section_key("lan", ip_address)
	_rejection = ""
	guest.lan.join(ip_address, "Guest", "incorrect")
	if not await wait_for(func() -> bool: return _failure == "Incorrect lobby password.", "An incorrect password should be rejected."):
		return
	if not host.lan.state.names[1].is_empty():
		fail("An incorrect password reserved the guest seat.")
		return
	if not test_address.is_empty():
		guest.lan.find_lobby(ip_address)
	if not await wait_for(func() -> bool: return guest.lan.lobbies.has(ip_address), "The locked lobby should remain visible."):
		return
	guest.lan.join(ip_address, "Guest", "friends only")
	if not await wait_for(func() -> bool: return guest.lan.state.has("seat"), "Guest should join with the right password."):
		return
	var socket = guest.lan._socket
	host.lan.send({"type": "start"})
	if not await wait_for(func() -> bool: return guest.lan.state.get("seconds", 0) > 0, "Both setup screens should acknowledge loading."):
		return
	var initial_build: Dictionary = guest.lan.state.build.duplicate(true)
	var invalid := initial_build.duplicate(true)
	invalid.stats.Attack += 1
	guest.lan.send({"type": "ready", "match": guest.lan.state.match, "build": invalid})
	if not await wait_for(func() -> bool: return _rejection == "Spend all 240 attribute points.", "Server did not reject the submitted over-budget build."):
		return
	var changed: Dictionary = guest.lan.rules.preset("mage")
	guest._lan_screen._apply_preset("mage")
	guest._lan_screen._send_build("ready")
	host._lan_screen._send_build("ready")
	if not await wait_for(func() -> bool: return is_instance_valid(guest.fight) and guest.lan.state.phase == Match.Phase.FIGHT, "Both players should start a fight."):
		return
	if not Match.Data.STATS.all(func(stat: String) -> bool: return guest.fight.bout.fighters[1].stats[stat] == changed.stats[stat]):
		fail("The server should use the accepted build, not an earlier invalid submission.")
		return
	var match_id: String = host.lan.state.match
	var seat := int(host.fight.bout.active)
	var active = host if seat == 0 else guest
	var inactive = guest if seat == 0 else host
	var action: String = active.fight.bout.choose("hybrid")
	var command := {"type": "turn", "match": match_id, "token": active.lan.state.token, "action": action}
	inactive.lan.send(command)
	active.lan.send(command)
	active.lan.send(command)
	if not await wait_for(func() -> bool: return host.lan.state.get("turn", 0) == 1 and guest.lan.state.get("turn", 0) == 1, "One valid action should resolve on both peers."):
		return

	while host.lan.state.phase == Match.Phase.FIGHT:
		var turn := int(host.lan.state.turn)
		var actor = host if not host.lan.state.token.is_empty() else guest
		if not await wait_for(func() -> bool: return is_instance_valid(actor.fight) and not actor.fight._locked and int(actor.lan.state.turn) == turn, "The active fighter should be able to act after animation."):
			return
		if turn == 2:
			active.lan.send(command)
		actor.fight.play_action(actor.fight.bout.choose("hybrid"))
		if not await wait_for(func() -> bool: return int(host.lan.state.turn) == turn + 1, "Exactly one action should advance the turn."):
			return
	if not await wait_for(func() -> bool: return host.current_screen == "multiplayer" and guest.current_screen == "multiplayer", "Both players should see the match result."):
		return
	if int(guest.lan.state.winner) != int(host.lan.state.winner):
		fail("Both clients should display the same winner.")
		return
	host._lan_screen._vote(true)
	guest._lan_screen._vote(true)
	if not await wait_for(func() -> bool: return guest.lan.state.phase == Match.Phase.LOBBY, "Mutual rematch should return to the lobby."):
		return
	if guest.lan._socket != socket:
		fail("Rematch replaced the TLS connection.")
		return
	host.lan.send({"type": "start"})
	if not await wait_for(func() -> bool: return guest.lan.state.phase == Match.Phase.SETUP and guest.lan.state.seconds > 0, "Rematch should reopen two-minute setup."):
		return
	if guest.lan.state.match == match_id or guest.lan.state.ready.has(true):
		fail("Rematch reused the previous match ID or Ready state.")
		return
	guest._lan_screen._apply_preset("guard")
	guest._lan_screen._send_build("ready")
	host._lan_screen._apply_preset("weapon")
	host._lan_screen._send_build("ready")
	if not await wait_for(func() -> bool: return guest.lan.state.phase == Match.Phase.FIGHT, "Both edited rematch builds should validate."):
		return
	active.lan.send(command)
	await process_frame
	await process_frame
	if host.lan._host.bout.turn != 0 or guest.lan._socket != socket:
		fail("A stale request affected the new match or replaced its connection.")
		return
	guest.lan.leave_lobby()
	if not await wait_for(func() -> bool: return host.lan.state.is_empty(), "Leaving the duel should close the host session."):
		return
	if not _start_host("Open playtest", ""):
		return
	if not test_address.is_empty():
		guest.lan.find_lobby(ip_address)
	if not await wait_for(func() -> bool:
		return guest.lan.lobbies.has(ip_address) and guest.lan.lobbies[ip_address].name == "Open playtest",
		"Guest should discover the next lobby."):
		return
	if guest.lan.lobbies[ip_address].locked:
		fail("The open lobby should not advertise a password.")
		return
	guest.lan.join(ip_address, "Guest", "")
	if not await wait_for(func() -> bool: return guest.lan.state.has("seat"), "Guest should join the open lobby without a password."):
		return
	host.queue_free()
	guest.queue_free()
	socket = null
	await process_frame
	print("LAN lobby, TLS, validation, two-player fight, and rematch passed.")
	quit()

func _start_host(title: String, password: String) -> bool:
	if ip_address == "127.0.0.1":
		host.lan.host(title, "Host", password, ip_address)
	else:
		var screen = host._lan_screen
		var options: OptionButton = screen._host_network
		for index in options.item_count:
			if options.get_item_metadata(index).address == ip_address:
				options.select(index)
				screen.player_name = "Host"
				screen._title_field.text = title
				screen._host_password.text = password
				screen._host()
				break
	if host.lan.host_address != ip_address:
		return fail("Host did not bind the selected network address.")
	return true

func _check_build_rules() -> bool:
	var rules := Match.new(host.lan.rules.data)
	var valid := rules.preset("hybrid")
	var illegal_armor := valid.duplicate(true)
	illegal_armor.gear.armor.helmet = valid.gear.armor.chest
	var illegal_spells := valid.duplicate(true)
	illegal_spells.gear.spells.append(illegal_spells.gear.spells[0])
	if rules.build_error(illegal_armor).is_empty() or rules.build_error(illegal_spells).is_empty():
		return fail("Build validation accepted a piece in the wrong slot or a duplicate spell.")
	rules.names.assign(["Host", "Guest"])
	rules.request(0, {"type": "start"}, 10)
	rules.request(0, {"type": "loaded", "match": rules.match_id}, 20)
	rules.request(1, {"type": "loaded", "match": rules.match_id}, 20)
	var selected := rules.preset("mage")
	rules.request(1, {"type": "build", "match": rules.match_id, "build": selected}, 30)
	if rules.tick(20 + Match.BUILD_TIME - 1) or not rules.tick(20 + Match.BUILD_TIME):
		return fail("Setup should last exactly two minutes after both seats load.")
	if rules.bout == null or rules.bout.fighters[1].stats != selected.stats:
		return fail("Setup timeout should use the last legal draft.")
	return true
