extends SceneTree
## Exercise the same title-screen flow and TLS transport used by two desktop players.

const Game = preload("res://game/screens/cinder_league.tscn")
const Content = preload("res://game/catalog/content_catalog.gd")
const Match = preload("res://game/multiplayer/versus_match.gd")
const Session = preload("res://game/multiplayer/lan_session.gd")
const TailscalePeers = preload("res://game/multiplayer/tailscale_peers.gd")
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
	var lobby_music: AudioStreamOggVorbis = host._music_for_screen()
	if lobby_music != host.TITLE_THEME or not lobby_music.loop:
		fail("Opening Multiplayer should keep the looping title theme.")
		return
	guest.lan.left.connect(func(message: String) -> void: _failure = message)
	guest.lan.problem.connect(func(message: String) -> void: _rejection = message)
	if not _check_tailscale_peers() or not _check_build_rules():
		return
	if not _start_host("TLS playtest", "friends only", 0):
		return
	var setup_music: AudioStreamOggVorbis = host._music_for_screen()
	var first_arena: int = host.lan.state.arena
	if setup_music == null or setup_music.resource_path != Content.champion_music(first_arena) or not setup_music.loop:
		fail("The waiting setup screen should play the selected arena's looping champion theme.")
		return
	for arena in host.lan.rules.data.arenas.size():
		var theme := Content.champion_music(arena)
		if not theme.ends_with("/champion/fight.ogg") or not ResourceLoader.exists(theme):
			fail("Every arena should supply a boss track.")
			return
		var instrumental := load(theme) as AudioStreamOggVorbis
		if instrumental == null or not instrumental.loop:
			fail("Every arena's boss track should loop.")
			return
	var waiting_screen = host._lan_screen
	var waiting_ready: Button = waiting_screen._ready_button
	if (waiting_screen._players.text != "Waiting for an opponent" or not waiting_screen._host_ip.visible
			or not waiting_ready.disabled or waiting_screen._spin.Attack.editable
			or waiting_screen.find_children("*", "BaseButton", true, false).any(
				func(button: BaseButton) -> bool: return button.is_in_group("build_controls") and not button.disabled)):
		fail("The waiting host should have manual build edits and Ready locked.")
		return
	var host_preset: OptionButton = waiting_screen.find_child("BuildPresets", true, false)
	var preview: Dictionary = host.lan.rules.preset("mage")
	if host_preset == null or host_preset.disabled or host_preset.text != "Hybrid":
		fail("The waiting host should be able to choose a starting preset.")
		return
	host_preset.item_selected.emit(Match.PRESETS.keys().find("mage"))
	if (host_preset.text != "Mage" or waiting_screen._draft != preview or host.lan.state.build == preview
			or not waiting_ready.disabled or waiting_screen._spin.Attack.editable):
		fail("Waiting should preview a preset without committing it or unlocking manual edits.")
		return
	if not test_address.is_empty():
		for address in host.lan.host_addresses:
			guest.lan.find_lobby(address)
			if not await wait_for(func() -> bool: return guest.lan.lobbies.has(address), "The lobby should answer on %s." % address):
				return
		var own_routes: Array = guest.lan.lobby_addresses().filter(func(address: String) -> bool: return address in host.lan.host_addresses)
		if own_routes.size() != 1:
			fail("The same lobby should appear once across all available addresses.")
			return
		guest.lan.find_lobby(ip_address)
	else:
		var now := Time.get_ticks_msec()
		guest.lan._discovery_at = now + 60_000
		var refresh: Button = guest._lan_screen.find_child("RefreshLobbies", true, false)
		refresh.pressed.emit()
		if not guest.lan.searching or not Match.whole(guest.lan._discovery_at - now, 10_000, 10_100):
			fail("Refresh should show search progress immediately and schedule the next scan in ten seconds.")
			return
	if not await wait_for(func() -> bool: return guest.lan.lobbies.has(ip_address), "Guest could not discover the TLS lobby."):
		return
	var listing: Dictionary = guest.lan.lobbies[ip_address]
	if not listing.locked or listing.league != 0 or listing.arena != first_arena or listing.host != "Host":
		fail("Guest should see the lock status, league cap, arena, and host.")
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
	if not host.lan.state.names[1].is_empty() or host.lan.state.phase != Match.Phase.LOBBY or host.lan.state.seconds != 0:
		fail("An incorrect password should leave the host waiting with no countdown.")
		return
	if not test_address.is_empty():
		guest.lan.find_lobby(ip_address)
	if not await wait_for(func() -> bool: return guest.lan.lobbies.has(ip_address), "The locked lobby should remain visible."):
		return
	_join_from_row("TLS playtest", "friends only")
	if not await wait_for(func() -> bool: return guest.lan.state.has("seat"), "Guest should join with the right password."):
		return
	var socket = guest.lan._socket
	if not await wait_for(func() -> bool: return guest.lan.state.get("seconds", 0) > 0, "Both setup screens should acknowledge loading."):
		return
	if guest._music_for_screen() != setup_music or guest.lan.state.arena != first_arena:
		fail("Joining should give the guest the same arena and setup theme.")
		return
	if (host.lan.state.phase != Match.Phase.SETUP or guest.lan.state.phase != Match.Phase.SETUP
			or host.lan.state.seconds != guest.lan.state.seconds
			or waiting_ready != waiting_screen._ready_button or waiting_ready.disabled or not waiting_screen._spin.Attack.editable
			or not guest._lan_screen._spin.Attack.editable or not _has_toast(host, "Guest joined the lobby.")
			or host.lan.rules.level_cap != int(host.lan.rules.data.rules.arena_caps[0])
			or guest.lan.rules.level_cap != host.lan.rules.level_cap
			or guest.lan.rules.budget() != host.lan.rules.budget()):
		fail("A successful join should unlock both forms on a shared countdown and tell the host who joined.")
		return
	if not await wait_for(func() -> bool: return host.lan.state.build == preview,
			"The waiting host's preset should apply when the countdown starts."):
		return
	var initial_build: Dictionary = guest.lan.state.build.duplicate(true)
	var invalid := initial_build.duplicate(true)
	invalid.stats.Attack += 1
	guest.lan.send({"type": "ready", "match": guest.lan.state.match, "build": invalid})
	var budget_error := "Spend all %d attribute points." % guest.lan.rules.budget()
	if not await wait_for(func() -> bool: return _rejection == budget_error, "Server did not reject the submitted over-budget build."):
		return
	if not _has_toast(guest, budget_error):
		fail("Build errors should appear in a toast.")
		return
	var changed: Dictionary = guest.lan.rules.preset("brute")
	var preset_menu: OptionButton = guest._lan_screen.find_child("BuildPresets", true, false)
	var brute_index := Match.PRESETS.keys().find("brute")
	if (preset_menu == null or preset_menu.disabled or preset_menu.item_count != Match.PRESETS.size()
			or preset_menu.text != "Hybrid"):
		fail("Setup should offer every build preset in its menu.")
		return
	for index in Match.PRESETS.size():
		preset_menu.item_selected.emit(index)
		var build: Dictionary = guest.lan.rules.preset(Match.PRESETS.keys()[index])
		if (preset_menu.selected != index or guest._lan_screen._draft != build
				or not Match.Data.STATS.all(func(stat: String) -> bool:
					return guest._lan_screen._spin[stat].value == build.stats[stat])):
			fail("Switching presets should display every attribute and the correct loadout for %s." % preset_menu.get_item_text(index))
			return
	preset_menu.item_selected.emit(brute_index)
	guest._lan_screen._spin.Strength.value -= 1
	if preset_menu.text != "Custom":
		fail("Manual edits should clear the selected preset.")
		return
	preset_menu.item_selected.emit(brute_index)
	guest._lan_screen._send_build("ready")
	if not await wait_for(func() -> bool: return _has_toast(host, "Guest is ready."), "Host should see the guest's ready toast."):
		return
	if not await wait_for(func() -> bool: return preset_menu.disabled, "Ready should lock the preset selector."):
		return
	if not await wait_for(func() -> bool: return not _has_toast(host, "Guest is ready."), "Ready toasts should dismiss automatically."):
		return
	host._lan_screen._send_build("ready")
	if not await _check_toss(true):
		return
	if not _has_toast(guest, "Host is ready."):
		fail("The last player's Ready notice should carry into the coin toss.")
		return
	if host.fight.stage.arena != first_arena or host._music_for_screen() != setup_music:
		fail("The fight should use the arena and champion track chosen before setup.")
		return
	if not Match.Data.STATS.all(func(stat: String) -> bool: return guest.fight.bout.fighters[1].stats[stat] == changed.stats[stat]):
		fail("The server should use the accepted build, not an earlier invalid submission.")
		return
	var match_id: String = host.lan.state.match
	var seat := int(host.fight.bout.active)
	var active = host if seat == 0 else guest
	var inactive = guest if seat == 0 else host
	var command := {"type": "turn", "match": match_id, "token": active.lan.state.token, "action": "advance"}
	inactive.lan.send(command)
	_press(active, "battle_advance")
	if not active.fight._locked:
		fail("The forward shortcut should submit a move and lock input.")
		return
	active.lan.send(command)
	if not await wait_for(func() -> bool: return host.lan.state.get("turn", 0) == 1 and guest.lan.state.get("turn", 0) == 1, "One valid action should resolve on both peers."):
		return
	if not _check_forward_step(active, inactive):
		return
	if not await wait_for(func() -> bool: return not inactive.fight._locked, "The other player should get the next turn."):
		return
	_press(inactive, "battle_advance")
	if not await wait_for(func() -> bool: return host.lan.state.turn == 2 and guest.lan.state.turn == 2, "Both players should be able to step forward with the same shortcut."):
		return
	if not _check_forward_step(inactive, active):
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
	if not await wait_for(func() -> bool: return host._lan_outcome_ready and guest._lan_outcome_ready, "Both players should see the arena result."):
		return
	if (int(guest.lan.state.winner) != int(host.lan.state.winner) or host.current_screen != "battle" or guest.current_screen != "battle"
			or not host._lan_overlay.visible or not guest._lan_overlay.visible):
		fail("Both clients should agree on the winner and show the rematch buttons inside the arena.")
		return
	var winner: int = host.lan.state.winner
	if host.fight.stage.result_winner != winner or guest.fight.stage.result_winner != (1 - winner if winner >= 0 else winner):
		fail("The celebration should follow the winner's screen position on both clients.")
		return
	if winner >= 0 and (host._music_for_screen() != (host.VICTORY_THEME if winner == 0 else host.DEFEAT_THEME)
			or guest._music_for_screen() != (guest.VICTORY_THEME if winner == 1 else guest.DEFEAT_THEME)):
		fail("Victory and defeat should select the shared themes from each player's perspective.")
		return
	_press(host, "versus_rematch")
	if not await wait_for(func() -> bool: return guest.lan.state.votes[0], "Both players should see the host's rematch vote."):
		return
	_press(guest, "versus_rematch")
	if not await wait_for(func() -> bool: return guest.lan.state.phase == Match.Phase.SETUP and guest.lan.state.seconds > 0, "Mutual rematch should reopen two-minute setup."):
		return
	if guest.lan._socket != socket:
		fail("Rematch replaced the TLS connection.")
		return
	var rematch_arena: int = host.lan.state.arena
	var rematch_music: AudioStream = host._music_for_screen()
	if (guest.lan.state.arena != rematch_arena or rematch_music != guest._music_for_screen()
			or rematch_music.resource_path != Content.champion_music(rematch_arena)):
		fail("A rematch should pick a shared arena and champion track before setup.")
		return
	if guest.lan.state.match == match_id or guest.lan.state.ready.has(true) or guest.lan.state.league != 0:
		fail("Rematch reused the previous match ID or Ready state.")
		return
	guest._lan_screen._preset.item_selected.emit(Match.PRESETS.keys().find("guard"))
	guest._lan_screen._send_build("ready")
	host._lan_screen._preset.item_selected.emit(Match.PRESETS.keys().find("weapon"))
	host._lan_screen._send_build("ready")
	if not await _check_toss(false):
		return
	if (host.lan.rules.data.arenas.size() > 1 and rematch_arena == first_arena
			or host.fight.stage.arena != rematch_arena or host._music_for_screen() != rematch_music):
		fail("A random rematch should use a different arena and keep that arena through the fight.")
		return
	active.lan.send(command)
	await process_frame
	await process_frame
	if host.lan._host.bout.turn != 0 or guest.lan._socket != socket:
		fail("A stale request affected the new match or replaced its connection.")
		return
	if not await _check_guard_display():
		return
	guest._lan_leave.pressed.emit()
	if not await wait_for(func() -> bool: return host.lan.state.is_empty(), "Leaving the duel should close the host session."):
		return
	if host._music_for_screen() != lobby_music or guest._music_for_screen() != lobby_music:
		fail("Leaving the duel should restore the lobby music.")
		return
	var arenas: Array = host.lan.rules.data.arenas
	var suncrest := arenas.find_custom(func(arena: Dictionary) -> bool: return arena.name == "The Suncrest Bastion")
	var hollowroot := arenas.find_custom(func(arena: Dictionary) -> bool: return arena.name == "The Hollowroot Vault")
	if suncrest < 0 or hollowroot < 0:
		fail("The mixed-cap playtest needs Suncrest and Hollowroot.")
		return
	var cap := "Build cap  ·  The Hollowroot Vault  ·  Lv. %d" % int(host.lan.rules.data.rules.arena_caps[hollowroot])
	if not _start_host("Open playtest", "", hollowroot, suncrest):
		return
	if not test_address.is_empty():
		guest.lan.find_lobby(ip_address)
	else:
		guest.lan.refresh_lobbies()
	if not await wait_for(func() -> bool:
		return guest.lan.lobbies.has(ip_address) and guest.lan.lobbies[ip_address].name == "Open playtest",
		"Guest should discover the next lobby."):
		return
	if guest.lan.lobbies[ip_address].locked:
		fail("The open lobby should not advertise a password.")
		return
	if not _shows_venue_and_cap(guest._lan_screen._lobby_list, arenas[suncrest].name, cap):
		fail("The lobby listing should name the venue and the build cap independently.")
		return
	_join_from_row("Open playtest")
	if not await wait_for(func() -> bool: return guest.lan.state.has("seat"), "Guest should join the open lobby without a password."):
		return
	if not await wait_for(func() -> bool: return guest.lan.state.seconds > 0, "The fixed-arena lobby should enter setup."):
		return
	if (guest.lan.state.arena != suncrest or guest.lan.state.league != hollowroot
			or not _shows_venue_and_cap(host._lan_screen, arenas[suncrest].name, cap)
			or not _shows_venue_and_cap(guest._lan_screen, arenas[suncrest].name, cap)):
		fail("Both setup screens should show Suncrest as the venue and Hollowroot as the build cap.")
		return
	host._lan_screen._send_build("ready")
	guest._lan_screen._send_build("ready")
	if not await _check_toss(true):
		return
	if host.fight.stage.arena != suncrest or guest.fight.stage.arena != suncrest:
		fail("Both players should fight in the venue the host selected.")
		return
	host.queue_free()
	guest.queue_free()
	socket = null
	await process_frame
	print("LAN lobby, TLS, validation, two-player fight, and rematch passed.")
	quit()

func _press(client: Control, binding: String) -> void:
	var event := InputEventKey.new()
	event.keycode = client.key_bindings[binding]
	event.pressed = true
	client._input(event)

func _check_guard_display() -> bool:
	var defender := host if host.fight.bout.active == 0 else guest
	var opponent := guest if defender == host else host
	for turn in 3:
		var actor := opponent if turn == 1 else defender
		var waiting := defender if turn == 1 else opponent
		_press(actor, "battle_guard" if turn == 0 else "battle_advance")
		if not await wait_for(func() -> bool:
			return not waiting.fight._locked and not actor.fight._versus_animating,
			"Both clients should finish the turn before checking the fighter cards."):
			return false
		if actor.fight.hud.action_layer.visible or not waiting.fight.hud.action_layer.visible:
			return fail("Only the player who can act should see the controls.")
		for client in [defender, opponent]:
			var cards: Array = client.fight.hud.fighter_cards
			var side := 0 if client == defender else 1
			if cards[side].guard.is_visible_in_tree() != (turn < 2) or cards[1 - side].status.visible:
				return fail("Guard should follow the same fighter on both screens until their next action.")
	return true

func _check_forward_step(mover: Control, opponent: Control) -> bool:
	var local_stage = mover.fight.stage
	var remote_stage = opponent.fight.stage
	if (local_stage.event.action != "advance" or remote_stage.event.action != "advance"
			or local_stage.event.side != 0 or remote_stage.event.side != 1
			or local_stage.positions[0] <= local_stage.previous_positions[0]
			or remote_stage.positions[1] >= remote_stage.previous_positions[1]
			or mover.fight.hud.action_buttons.advance.glyph.symbol != "advance"):
		return fail("A forward step should move the local fighter right and the opponent left on their respective screens.")
	return true

func _check_toss(go_first: bool) -> bool:
	if not await wait_for(func() -> bool:
		return guest.lan.state.phase == Match.Phase.TOSS and guest._lan_overlay._toss_revealed and host._lan_overlay._toss_revealed,
		"Both players should see the coin toss."):
		return false
	var boss_music := Content.champion_music(host.fight.stage.arena)
	if (host._music_for_screen().resource_path != boss_music or guest._music_for_screen().resource_path != boss_music):
		return fail("Both players should hear the chosen arena's boss track as soon as the coin toss starts.")
	var winner: int = host.lan._host.toss_winner
	var chosen := host if winner == 0 else guest
	var other := guest if winner == 0 else host
	if (host.fight.stage.arena != guest.fight.stage.arena or not host.fight._locked or not guest.fight._locked
			or not host.lan.state.token.is_empty() or not guest.lan.state.token.is_empty()
			or not other._lan_overlay._buttons.is_empty()):
		return fail("Only the toss winner should have a choice, with combat locked in the same arena on both clients.")
	for client in [host, guest]:
		var screen = client.fight
		var fighters: Array = screen.bout.fighters
		if (screen.hud.fighter_cards[0].name.text != fighters[screen.local_side].name
				or screen.hud.fighter_cards[1].name.text != fighters[1 - screen.local_side].name
				or screen.stage.left_loadout != fighters[screen.local_side].loadout
				or screen.stage.right_loadout != fighters[1 - screen.local_side].loadout):
			return fail("Both clients should see their own fighter, gear, and meters on the left.")
	var rejected: Dictionary = host.lan._host.request(1 - winner,
		{"type": "choose_first", "match": host.lan.state.match, "first": 1 - winner}, Time.get_ticks_msec())
	if not rejected.has("error"):
		return fail("The host accepted an opening choice from the wrong seat.")
	var action := "versus_first" if go_first else "versus_second"
	if not await wait_for(func() -> bool: return not chosen._lan_overlay._buttons[action].disabled, "The coin toss winner's shortcut should become available."):
		return false
	_press(chosen, action)
	if not await wait_for(func() -> bool: return guest.lan.state.phase == Match.Phase.FIGHT, "The toss winner should be able to start the fight."):
		return false
	var first := winner if go_first else 1 - winner
	if (host.fight.bout.active != first or guest.fight.bout.active != first
			or host.fight._locked != (first != 0) or guest.fight._locked != (first != 1)):
		return fail("Both clients should grant the opening turn to the chosen player.")
	return true

func _start_host(title: String, password: String, league: int, arena: int = Match.RANDOM_ARENA) -> bool:
	if ip_address == "127.0.0.1":
		host.lan.host(title, "Host", password, ip_address, league, arena)
		if host.lan.host_addresses != PackedStringArray([ip_address]):
			return fail("Host did not bind the loopback address.")
	else:
		var screen = host._lan_screen
		screen.player_name = "Host"
		screen._title_field.text = title
		screen._host_password.text = password
		screen._league_field.select(league)
		screen._arena_field.select(arena + 1)
		screen._host()
		if host.lan.host_addresses != Session.available_host_addresses() or ip_address not in host.lan.host_addresses:
			return fail("Host did not bind all eligible network addresses.")
	return true

func _join_from_row(title: String, password: String = "") -> void:
	var screen = guest._lan_screen
	screen.player_name = "Guest"
	for button: Button in screen._lobby_list.find_children("*", "Button", true, false):
		if button.accessibility_name == "Join " + title:
			button.pressed.emit()
			if screen._password_row.visible:
				screen._join_password.text = password
				screen._join_password.text_submitted.emit(password)
			return

func _has_toast(client: Control, message: String) -> bool:
	return client._lan_screen._toasts.find_children("*", "Label", true, false).any(
		func(label: Label) -> bool: return label.text == message)

func _shows_venue_and_cap(panel: Control, venue: String, cap: String) -> bool:
	var labels := panel.find_children("*", "Label", true, false)
	return (labels.any(func(label: Label) -> bool: return label.text == venue)
		and labels.any(func(label: Label) -> bool: return label.text == cap))

func _check_tailscale_peers() -> bool:
	var status := {"BackendState": "Running", "Peer": {
		"online": {"Online": true, "TailscaleIPs": ["100.64.0.2", "fd7a:115c:a1e0::2", "invalid"]},
		"offline": {"Online": false, "TailscaleIPs": ["100.64.0.3"]},
	}}
	if TailscalePeers.peer_addresses(status) != PackedStringArray(["100.64.0.2"]):
		return fail("Tailscale discovery should use online IPv4 peers.")
	status.BackendState = "Stopped"
	if not TailscalePeers.peer_addresses(status).is_empty():
		return fail("A disconnected Tailscale client should leave LAN discovery available on its own.")
	return true

func _check_build_rules() -> bool:
	var data: Match.Data = host.lan.rules.data
	for league in data.arenas.size():
		var capped := Match.new(data, league)
		for style in Match.PRESETS:
			if not capped.build_error(capped.preset(style)).is_empty():
				return fail("Every preset should be legal in every league.")
	var amber := Match.new(data, 0)
	var restricted := amber.preset("mage")
	restricted.gear.spells = ["pocket_anvil"]
	if amber.build_error(restricted).is_empty():
		return fail("An Amber Ring lobby should reject higher-tier spells.")
	var rules := Match.new(host.lan.rules.data)
	var valid := rules.preset("hybrid")
	var illegal_armor := valid.duplicate(true)
	illegal_armor.gear.armor.helmet = valid.gear.armor.chest
	var illegal_spells := valid.duplicate(true)
	illegal_spells.gear.spells.append(illegal_spells.gear.spells[0])
	if rules.build_error(illegal_armor).is_empty() or rules.build_error(illegal_spells).is_empty():
		return fail("Build validation accepted a piece in the wrong slot or a duplicate spell.")
	rules.open_lobby("Host")
	if not rules.request(0, {"type": "ready", "match": "", "build": valid}, 10).has("error"):
		return fail("A waiting host should not be able to confirm a build.")
	rules.admit_guest("Guest")
	rules.request(0, {"type": "loaded", "match": rules.match_id}, 20)
	var selected := rules.preset("mage")
	if (rules.deadline != 0
			or not rules.request(0, {"type": "build", "match": rules.match_id, "build": selected}, 25).has("error")
			or not rules.request(0, {"type": "ready", "match": rules.match_id, "build": selected}, 25).has("error")):
		return fail("The server should reject edits and Ready while waiting for the second setup screen.")
	rules.request(1, {"type": "loaded", "match": rules.match_id}, 30)
	rules.request(1, {"type": "build", "match": rules.match_id, "build": selected}, 31)
	if rules.tick(30 + Match.BUILD_TIME - 1) or not rules.tick(30 + Match.BUILD_TIME):
		return fail("Setup should last exactly two minutes after both seats load.")
	if rules.bout == null or rules.bout.fighters[1].stats != selected.stats:
		return fail("Setup timeout should use the last legal draft.")
	if (rules.phase != Match.Phase.TOSS or rules.tick(rules.deadline - 1) or not rules.tick(rules.deadline)
			or rules.phase != Match.Phase.FIGHT or rules.bout.active != rules.toss_winner):
		return fail("An unanswered coin toss should give the first turn to the toss winner.")
	return true
