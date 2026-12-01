extends VBoxContainer
## Shared lobby and build controls. The session validates and commits their requests.

signal back

const Session = preload("res://game/multiplayer/lan_session.gd")
const Match = preload("res://game/multiplayer/versus_match.gd")
const ShopView = preload("res://game/screens/shops/shop_view.gd")
const SLOT_NAMES := {"helmet": "Helmet", "chest": "Chest", "pants": "Legs", "shoes": "Boots", "shield": "Shield"}

var session: Session
var player_name := ""
var _palette := ShopView.new("amber-ring")
var _view := -2
var _selected := ""
var _draft := {}
var _name: LineEdit
var _title_field: LineEdit
var _host_password: LineEdit
var _host_network: OptionButton
var _host_network_hint: Label
var _join_password: LineEdit
var _lobby_list: ItemList
var _join_button: Button
var _start_button: Button
var _ready_button: Button
var _vote_button: Button
var _notice: Label
var _clock: Label
var _players: Label
var _host_ip: Label
var _points: Label
var _gear_panel: VBoxContainer
var _spin := {}
var _save_timer: Timer

func _ready() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	session.lobbies_changed.connect(_refresh_browser)
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = .18
	add_child(_save_timer)
	_save_timer.timeout.connect(_submit_draft)
	show_state(session.state)

func show_state(state: Dictionary) -> void:
	var phase := int(state.get("phase", -1))
	if phase == Match.Phase.FIGHT:
		return
	if phase != _view:
		_view = phase
		_save_timer.stop()
		for child in get_children():
			if child != _save_timer:
				remove_child(child)
				child.queue_free()
		_notice = _label(self, "", 16)
		_notice.hide()
		match phase:
			Match.Phase.LOBBY: _lobby()
			Match.Phase.SETUP: _setup(state)
			Match.Phase.RESULT: _results()
			_: _browser()
	if state.is_empty():
		return
	if phase in [Match.Phase.LOBBY, Match.Phase.SETUP, Match.Phase.RESULT]:
		_refresh_match(state)

func show_error(message: String) -> void:
	_notice.text = message
	_notice.visible = not message.is_empty()
	if _view == -1:
		_refresh_browser()

func _browser() -> void:
	var name_row := HBoxContainer.new()
	add_child(name_row)
	_label(name_row, "Gladiator name", 17)
	_name = _field(name_row, "Your name", 24)
	_name.text = player_name
	_name.text_changed.connect(func(value: String) -> void: player_name = value)
	var grid := HBoxContainer.new()
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("separation", 14)
	add_child(grid)
	var listing := _pane(grid)
	_label(listing, "Network lobbies", 24)
	_lobby_list = ItemList.new()
	_lobby_list.size_flags_vertical = SIZE_EXPAND_FILL
	_lobby_list.custom_minimum_size = Vector2(290, 190)
	listing.add_child(_lobby_list)
	_lobby_list.item_selected.connect(_select_lobby)
	_lobby_list.item_activated.connect(func(index: int) -> void:
		_select_lobby(index)
		if _join_password.visible:
			_join_password.grab_focus()
		else:
			_join())
	_join_password = _field(listing, "Lobby password", 64, true)
	_join_password.hide()
	_join_password.text_submitted.connect(func(_text: String) -> void: _join())
	_join_button = _button(listing, "Join", _join, true)
	var direct := HBoxContainer.new()
	listing.add_child(direct)
	var address := _field(direct, "Host’s network IP", 15)
	_button(direct, "Find by IP", func() -> void: session.find_lobby(address.text.strip_edges()))
	address.text_submitted.connect(func(value: String) -> void: session.find_lobby(value.strip_edges()))
	var hosting := _pane(grid)
	_label(hosting, "Host a lobby", 24)
	_title_field = _field(hosting, "Lobby name", 36)
	_label(hosting, "Hosting network", 17)
	_host_network = OptionButton.new()
	_host_network.accessibility_name = "Hosting network"
	_host_network.fit_to_longest_item = false
	_host_network.custom_minimum_size.y = 40
	hosting.add_child(_host_network)
	_palette.style_button(_host_network)
	for interface in Session.host_interfaces():
		_host_network.add_item(interface.label)
		_host_network.set_item_metadata(_host_network.item_count - 1, interface)
	_host_network_hint = _label(hosting, "", 15)
	_host_network_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_host_network.item_selected.connect(_show_network_hint)
	_show_network_hint(_host_network.selected)
	_host_password = _field(hosting, "Password for a locked lobby", 64, true)
	_label(hosting, "Leave the password blank for an open lobby.", 15)
	_button(hosting, "Host", _host, true).disabled = _host_network.item_count == 0
	_button(self, "Back", back.emit)
	_refresh_browser()

func _refresh_browser() -> void:
	if _view != -1 or not is_instance_valid(_lobby_list):
		return
	_lobby_list.clear()
	for address in session.lobbies:
		var lobby: Dictionary = session.lobbies[address]
		var suffix := ""
		if lobby.get("changed", false):
			suffix = "  ·  Certificate changed"
		elif lobby.locked:
			suffix = "  ·  Locked"
		_lobby_list.add_item("%s  ·  %s%s" % [lobby.name, address, suffix])
		var index := _lobby_list.item_count - 1
		_lobby_list.set_item_metadata(index, address)
		if address == _selected:
			_lobby_list.select(index)
	_join_button.disabled = not session.lobbies.has(_selected)
	_join_password.visible = not _join_button.disabled and session.lobbies[_selected].locked
	if _lobby_list.item_count == 0:
		_lobby_list.add_item("Searching this network…")
		_lobby_list.set_item_disabled(0, true)

func _select_lobby(index: int) -> void:
	var address: Variant = _lobby_list.get_item_metadata(index)
	if not address is String:
		return
	if _selected != address:
		_join_password.clear()
	_selected = address
	_join_password.visible = session.lobbies[address].locked
	_join_button.disabled = false

func _host() -> void:
	show_error("")
	var title := _title_field.text.strip_edges()
	var password := _host_password.text
	_host_password.clear()
	var network: Dictionary = _host_network.get_selected_metadata()
	session.host(title, player_name.strip_edges(), password, network.address)

func _show_network_hint(index: int) -> void:
	if index < 0:
		_host_network_hint.text = "Connect to a local network or VPN and reopen Multiplayer."
	elif _host_network.get_item_metadata(index).vpn:
		_host_network_hint.text = "Players on this VPN can join with Find by IP."
	else:
		_host_network_hint.text = ""
	_host_network_hint.visible = not _host_network_hint.text.is_empty()

func _join() -> void:
	if not session.lobbies.has(_selected):
		return
	if not Match.short_text(player_name.strip_edges(), 24):
		show_error("Enter your gladiator name before joining.")
		return
	show_error("")
	var password := _join_password.text if _join_password.visible else ""
	_join_password.clear()
	session.join(_selected, player_name.strip_edges(), password)

func _lobby() -> void:
	_players = _label(self, "", 24)
	_host_ip = _label(self, "Hosting on %s" % session.host_address, 16)
	_start_button = _button(self, "Start setup", func() -> void: session.send({"type": "start"}), true)
	_button(self, "Leave lobby", session.leave_lobby)

func _refresh_match(state: Dictionary) -> void:
	var names: Array = state.names
	var opponent := int(1 - state.seat)
	match _view:
		Match.Phase.LOBBY:
			_players.text = "%s  ·  %s" % [names[0], names[1] if not names[1].is_empty() else "Waiting for an opponent"]
			_start_button.visible = int(state.seat) == 0
			_host_ip.visible = _start_button.visible
			_start_button.disabled = names[1].is_empty()
		Match.Phase.SETUP:
			var seconds := int(state.seconds)
			_clock.text = ("Setup  ·  %d:%02d" % [seconds / 60, seconds % 60]
				if seconds > 0 else "Waiting for both players to load…")
			_players.text = "%s  ·  %s" % [names[opponent], "Ready" if state.ready[opponent] else "Preparing"]
			if state.ready[int(state.seat)]:
				_ready_button.text = "Ready"
				_ready_button.disabled = true
				_setup_lock(true)
			else:
				_ready_button.disabled = state.seconds <= 0 or not session.rules.build_error(_draft).is_empty()
		Match.Phase.RESULT:
			var winner := int(state.winner)
			_players.text = "Draw" if winner < 0 else ("Victory" if winner == int(state.seat) else "Defeat")
			_clock.text = "Rematch vote  ·  %d seconds" % state.seconds
			_vote_button.disabled = state.votes[int(state.seat)]
			_vote_button.text = "Waiting for opponent" if _vote_button.disabled else "Rematch"

func _setup(state: Dictionary) -> void:
	_draft = state.build.duplicate(true)
	_clock = _label(self, "", 25)
	_players = _label(self, "", 16)
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 14)
	grid.size_flags_vertical = SIZE_EXPAND_FILL
	add_child(grid)
	var attributes := _pane(grid)
	_label(attributes, "Attributes", 22)
	_points = _label(attributes, "", 16)
	_spin.clear()
	for stat in Match.Data.STATS:
		var row := HBoxContainer.new()
		attributes.add_child(row)
		var name := _label(row, stat, 17)
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		var input := SpinBox.new()
		input.max_value = session.rules.budget()
		input.value = _draft.stats[stat]
		row.add_child(input)
		_spin[stat] = input
		input.value_changed.connect(_set_stat.bind(stat))
	var presets := HBoxContainer.new()
	attributes.add_child(presets)
	for preset in ["weapon", "guard", "mage", "hybrid"]:
		var button := _button(presets, preset.capitalize(), _apply_preset.bind(preset))
		button.add_to_group("build_controls")
	var gear := _pane(grid)
	_label(gear, "Equipment", 22)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	gear.add_child(scroll)
	_gear_panel = VBoxContainer.new()
	_gear_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_gear_panel)
	var footer := HBoxContainer.new()
	add_child(footer)
	_ready_button = _button(footer, "Ready", func() -> void: _send_build("ready"), true)
	_button(footer, "Leave lobby", session.leave_lobby)
	_refresh_draft()
	_acknowledge_setup.call_deferred(str(state.match))

func _acknowledge_setup(match_id: String) -> void:
	if not session.state.is_empty() and session.state.match == match_id and session.state.phase == Match.Phase.SETUP:
		session.send({"type": "loaded", "match": match_id})

func _setup_lock(locked: bool) -> void:
	for input in _spin.values():
		input.editable = not locked
	for control in find_children("*", "BaseButton", true, false):
		if control.is_in_group("build_controls"):
			control.disabled = locked

func _set_stat(value: float, stat: String) -> void:
	_draft.stats[stat] = int(value)
	_refresh_draft()

func _apply_preset(style: String) -> void:
	_draft = session.rules.preset(style)
	for stat in _spin:
		_spin[stat].set_value_no_signal(_draft.stats[stat])
	_refresh_draft()

func _refresh_draft() -> void:
	var points := session.rules.budget()
	for value in _draft.stats.values():
		points -= int(value)
	_points.text = "%d points left" % points
	for stat in _spin:
		var input: SpinBox = _spin[stat]
		input.max_value = int(_draft.stats[stat]) + points
	for child in _gear_panel.get_children():
		_gear_panel.remove_child(child)
		child.queue_free()
	_inventory_row("Weapon", "weapon", "weapon")
	for slot in SLOT_NAMES:
		_inventory_row(SLOT_NAMES[slot], "armor", slot)
	_inventory_row("Potion", "potion", "draught")
	var spells := _stock("spell")
	_draft.gear.spells = _draft.gear.spells.filter(func(id: String) -> bool:
		return spells.any(func(item: Dictionary) -> bool: return item.id == id))
	var capacity := session.rules.data.spell_slots(int(_draft.stats.Magic))
	_draft.gear.spells.resize(mini(capacity, _draft.gear.spells.size()))
	_label(_gear_panel, "Prepared spells  ·  %d / %d" % [_draft.gear.spells.size(), capacity], 17)
	for item in spells:
		var toggle := CheckButton.new()
		toggle.text = item.name
		toggle.button_pressed = item.id in _draft.gear.spells
		toggle.disabled = not toggle.button_pressed and _draft.gear.spells.size() >= capacity
		toggle.toggled.connect(_set_spell.bind(item.id))
		_gear_panel.add_child(toggle)
		toggle.add_to_group("build_controls")
	_ready_button.disabled = session.state.seconds <= 0 or not session.rules.build_error(_draft).is_empty()
	_save_timer.start()

func _stock(kind: String, slot: String = "") -> Array[Dictionary]:
	var player := {"level": session.rules.data.max_level(), "stats": _draft.stats}
	var result: Array[Dictionary] = []
	for item: Dictionary in session.rules.data.items.values():
		var matches: bool = session.rules.data.is_prepared_spell(item) if kind == "spell" else item.kind == kind
		if (matches and (kind != "armor" or item.slot == slot) and not item.get("retired", false)
				and session.rules.data.lock_reason(player, item).is_empty()):
			result.append(item)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("order", 0)) < int(b.get("order", 0)))
	return result

func _inventory_row(caption: String, kind: String, field: String) -> void:
	var row := HBoxContainer.new()
	_gear_panel.add_child(row)
	var heading := _label(row, caption, 16)
	heading.custom_minimum_size.x = 80
	var pick := OptionButton.new()
	pick.size_flags_horizontal = SIZE_EXPAND_FILL
	pick.fit_to_longest_item = false
	row.add_child(pick)
	pick.add_to_group("build_controls")
	var equipped: String = _draft.gear.armor.get(field, "") if kind == "armor" else _draft.gear[field]
	var options := _stock(kind, field)
	if kind != "weapon":
		options.push_front({"id": "", "name": "None"})
	var selected := 0
	for index in options.size():
		pick.add_item(options[index].name)
		pick.set_item_metadata(index, options[index].id)
		if options[index].id == equipped:
			selected = index
	pick.select(selected)
	_set_gear(field, kind, pick.get_item_metadata(selected))
	pick.item_selected.connect(func(index: int) -> void:
		_set_gear(field, kind, pick.get_item_metadata(index))
		_save_timer.start())

func _set_gear(field: String, kind: String, id: String) -> void:
	if kind == "armor":
		if id.is_empty():
			_draft.gear.armor.erase(field)
		else:
			_draft.gear.armor[field] = id
	else:
		_draft.gear[field] = id

func _set_spell(enabled: bool, id: String) -> void:
	if enabled:
		_draft.gear.spells.append(id)
	else:
		_draft.gear.spells.erase(id)
	_refresh_draft()

func _submit_draft() -> void:
	if (_view == Match.Phase.SETUP and not session.state.is_empty()
			and not session.state.ready[int(session.state.seat)] and session.rules.build_error(_draft).is_empty()):
		_send_build("build")

func _send_build(type: String) -> void:
	_save_timer.stop()
	session.send({"type": type, "match": session.state.match, "build": _draft.duplicate(true)})

func _results() -> void:
	_players = _label(self, "", 34)
	_clock = _label(self, "", 18)
	var row := HBoxContainer.new()
	add_child(row)
	_vote_button = _button(row, "Rematch", _vote.bind(true), true)
	_button(row, "Leave", _vote.bind(false))

func _vote(yes: bool) -> void:
	session.send({"type": "vote", "match": session.state.match, "yes": yes})

func _pane(parent: Control) -> VBoxContainer:
	var pane := _palette.card(parent, 12)
	pane.get_parent().size_flags_horizontal = SIZE_EXPAND_FILL
	return pane

func _label(parent: Control, value: String, font_size: int) -> Label:
	return _palette.label(parent, value, font_size)

func _button(parent: Control, caption: String, action: Callable, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	parent.add_child(button)
	button.pressed.connect(action)
	_palette.style_button(button, false, accent)
	return button

func _field(parent: Control, caption: String, limit: int, secret: bool = false) -> LineEdit:
	var input := LineEdit.new()
	input.placeholder_text = caption
	input.accessibility_name = caption
	input.max_length = limit
	input.secret = secret
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	input.custom_minimum_size.y = 40
	parent.add_child(input)
	return input
