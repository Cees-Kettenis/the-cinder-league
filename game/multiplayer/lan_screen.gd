extends VBoxContainer
## Shared lobby and build controls. The session validates and commits their requests.

signal back

const Session = preload("res://game/multiplayer/lan_session.gd")
const Match = preload("res://game/multiplayer/versus_match.gd")
const ShopView = preload("res://game/screens/shops/shop_view.gd")
const SLOT_NAMES := {"helmet": "Helmet", "chest": "Chest", "pants": "Legs", "shoes": "Boots", "shield": "Shield"}
const JOIN_NOTICE_SECONDS := 5

var session: Session
var player_name := ""
var _palette := ShopView.new("amber-ring")
var _view := -2
var _selected := ""
var _draft := {}
var _setup_match := ""
var _waited_for_guest := false
var _name: LineEdit
var _title_field: LineEdit
var _host_password: LineEdit
var _join_password: LineEdit
var _lobby_list: ItemList
var _join_button: Button
var _refresh_button: Button
var _ready_button: Button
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
	if phase in [Match.Phase.TOSS, Match.Phase.FIGHT, Match.Phase.RESULT]:
		return
	# The host sees the same setup form while waiting and during the countdown.
	var next_view := Match.Phase.SETUP if phase == Match.Phase.LOBBY else phase
	if next_view != _view:
		_view = next_view
		_setup_match = ""
		_waited_for_guest = phase == Match.Phase.LOBBY
		_save_timer.stop()
		for child in get_children():
			if child != _save_timer:
				remove_child(child)
				child.queue_free()
		_notice = _label(self, "", 16)
		_notice.hide()
		match _view:
			Match.Phase.SETUP: _setup(state)
			_: _browser()
	if state.is_empty():
		return
	if phase in [Match.Phase.LOBBY, Match.Phase.SETUP]:
		_refresh_match(state)
	if phase == Match.Phase.SETUP and state.match != _setup_match:
		_setup_match = state.match
		_acknowledge_setup.call_deferred(_setup_match)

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
	var list_header := HBoxContainer.new()
	listing.add_child(list_header)
	_label(list_header, "Network lobbies", 24).size_flags_horizontal = SIZE_EXPAND_FILL
	_refresh_button = _button(list_header, "Refresh", session.refresh_lobbies)
	_refresh_button.name = "RefreshLobbies"
	_refresh_button.size_flags_horizontal = SIZE_SHRINK_END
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
	_host_password = _field(hosting, "Password for a locked lobby", 64, true)
	_label(hosting, "Leave the password blank for an open lobby.", 15)
	_button(hosting, "Host", _host, true)
	_button(self, "Back", back.emit)
	_refresh_browser()

func _refresh_browser() -> void:
	if _view != -1 or not is_instance_valid(_lobby_list):
		return
	_refresh_button.text = "Refreshing…" if session.searching else "Refresh"
	_lobby_list.clear()
	var addresses := session.lobby_addresses()
	for address in addresses:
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
	_join_button.disabled = _selected not in addresses
	_join_password.visible = not _join_button.disabled and session.lobbies[_selected].locked
	if _lobby_list.item_count == 0:
		_lobby_list.add_item("Searching for lobbies…" if session.searching else "No lobbies found.")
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
	session.host(title, player_name.strip_edges(), password)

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

func _refresh_match(state: Dictionary) -> void:
	var waiting: bool = state.phase == Match.Phase.LOBBY
	var seconds := int(state.seconds)
	var opponent := int(1 - state.seat)
	_host_ip.visible = waiting
	var joined := false
	if waiting:
		_clock.text = "Setup"
		_players.text = "Waiting for an opponent"
	else:
		_clock.text = ("Setup  ·  %d:%02d" % [seconds / 60, seconds % 60]
			if seconds > 0 else "Waiting for both players to load…")
		joined = _waited_for_guest and not state.ready[opponent] and (
			seconds == 0 or seconds > Match.BUILD_TIME / 1000 - JOIN_NOTICE_SECONDS)
		_players.text = ("%s joined" % state.names[opponent] if joined else
			"%s  ·  %s" % [state.names[opponent], "Ready" if state.ready[opponent] else "Preparing"])
	_players.add_theme_color_override("font_color", ShopView.GOLD if joined else ShopView.TEXT)
	_refresh_setup_controls()

func _setup(state: Dictionary) -> void:
	_draft = state.build.duplicate(true)
	_clock = _label(self, "", 25)
	_players = _label(self, "", 16)
	_host_ip = _label(self, "Hosting on %s" % ", ".join(session.host_addresses), 16)
	_host_ip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

func _acknowledge_setup(match_id: String) -> void:
	if not session.state.is_empty() and session.state.match == match_id and session.state.phase == Match.Phase.SETUP:
		session.send({"type": "loaded", "match": match_id})

func _can_edit() -> bool:
	var state := session.state
	return state.get("phase") == Match.Phase.SETUP and state.seconds > 0 and not state.ready[int(state.seat)]

func _refresh_setup_controls() -> void:
	var locked := not _can_edit()
	var at_spell_capacity: bool = _draft.gear.spells.size() >= session.rules.data.spell_slots(int(_draft.stats.Magic))
	for input in _spin.values():
		input.editable = not locked
	for control in find_children("*", "BaseButton", true, false):
		if control.is_in_group("build_controls"):
			control.disabled = locked or (control is CheckButton and not control.button_pressed and at_spell_capacity)
	_ready_button.disabled = locked or not session.rules.build_error(_draft).is_empty()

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
		toggle.toggled.connect(_set_spell.bind(item.id))
		_gear_panel.add_child(toggle)
		toggle.add_to_group("build_controls")
	_refresh_setup_controls()
	if _can_edit():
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
	if _can_edit() and session.rules.build_error(_draft).is_empty():
		_send_build("build")

func _send_build(type: String) -> void:
	_save_timer.stop()
	if _can_edit():
		session.send({"type": type, "match": session.state.match, "build": _draft.duplicate(true)})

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
