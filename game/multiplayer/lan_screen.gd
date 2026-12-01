extends VBoxContainer
## Shared lobby and build controls. The session validates and commits their requests.

signal back

const Session = preload("res://game/multiplayer/lan_session.gd")
const Match = preload("res://game/multiplayer/versus_match.gd")
const ShopView = preload("res://game/screens/shops/shop_view.gd")
const SLOT_NAMES := {"helmet": "Helmet", "chest": "Chest", "pants": "Legs", "shoes": "Boots", "shield": "Shield"}
const TOAST_DURATION := 3.5

var session: Session
var player_name := ""
var _palette := ShopView.new("amber-ring")
var _view := -2
var _draft := {}
var _listed_lobbies := {}
var _password_address := ""
var _setup_match := ""
var _waited_for_guest := false
var _opponent_ready := false
var _name: LineEdit
var _title_field: LineEdit
var _league_field: OptionButton
var _host_password: LineEdit
var _join_password: LineEdit
var _password_row: HBoxContainer
var _lobby_list: VBoxContainer
var _lobby_status: Label
var _refresh_button: Button
var _ready_button: Button
var _toast_layer: CanvasLayer
var _toasts: VBoxContainer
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
	_build_toast_layer()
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
			if child != _save_timer and child != _toast_layer:
				remove_child(child)
				child.queue_free()
		match _view:
			Match.Phase.SETUP: _setup(state)
			_: _browser()
	if state.is_empty():
		return
	if phase in [Match.Phase.LOBBY, Match.Phase.SETUP]:
		_refresh_match(state)
	if phase == Match.Phase.SETUP:
		_notify_setup(state)

func show_error(message: String) -> void:
	_toast(message, ShopView.TEXT)

func _build_toast_layer() -> void:
	_toast_layer = CanvasLayer.new()
	add_child(_toast_layer)
	_toasts = VBoxContainer.new()
	_toasts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toasts.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_toasts.add_theme_constant_override("separation", 6)
	_toast_layer.add_child(_toasts)
	_toasts.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toasts.offset_left = -380
	_toasts.offset_right = -20
	_toasts.offset_top = 76
	_toasts.offset_bottom = 76

func _toast(message: String, color: Color = ShopView.GOLD) -> void:
	if message.is_empty():
		return
	if _toasts.get_child_count() >= 3:
		var oldest := _toasts.get_child(0)
		_toasts.remove_child(oldest)
		oldest.queue_free()
	var card := _palette.card(_toasts, 0)
	var text := _palette.label(card, message, 16, color)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var panel: PanelContainer = card.get_parent()
	_palette.ignore_mouse(panel)
	panel.modulate.a = 0.0
	var fade := panel.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	fade.tween_property(panel, "modulate:a", 1.0, .15)
	fade.tween_interval(TOAST_DURATION)
	fade.tween_property(panel, "modulate:a", 0.0, .2)
	fade.tween_callback(panel.queue_free)

func _notify_setup(state: Dictionary) -> void:
	var opponent := 1 - int(state.seat)
	if state.match != _setup_match:
		if _waited_for_guest:
			_toast("%s joined the lobby." % state.names[opponent])
			_waited_for_guest = false
		_setup_match = state.match
		_opponent_ready = false
		_acknowledge_setup.call_deferred(_setup_match)
	notify_opponent_ready(state)

func notify_opponent_ready(state: Dictionary) -> void:
	var opponent := 1 - int(state.seat)
	if state.ready[opponent] and not _opponent_ready:
		_toast("%s is ready." % state.names[opponent])
	_opponent_ready = state.ready[opponent]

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
	var lobby_scroll := ScrollContainer.new()
	lobby_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	lobby_scroll.custom_minimum_size = Vector2(290, 190)
	lobby_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lobby_scroll.follow_focus = true
	listing.add_child(lobby_scroll)
	_lobby_list = VBoxContainer.new()
	_lobby_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_lobby_list.add_theme_constant_override("separation", 6)
	lobby_scroll.add_child(_lobby_list)
	_lobby_status = _label(_lobby_list, "", 16)
	_listed_lobbies.clear()
	_password_address = ""
	_password_row = HBoxContainer.new()
	listing.add_child(_password_row)
	_join_password = _field(_password_row, "Lobby password", 64, true)
	_join_password.text_submitted.connect(func(_text: String) -> void: _join(_password_address))
	_button(_password_row, "Join", func() -> void: _join(_password_address), true)
	_password_row.hide()
	var direct := HBoxContainer.new()
	listing.add_child(direct)
	var address := _field(direct, "Host’s network IP", 15)
	_button(direct, "Find by IP", func() -> void: session.find_lobby(address.text.strip_edges()))
	address.text_submitted.connect(func(value: String) -> void: session.find_lobby(value.strip_edges()))
	var hosting := _pane(grid)
	_label(hosting, "Host a lobby", 24)
	_title_field = _field(hosting, "Lobby name", 36)
	_label(hosting, "League cap", 17)
	_league_field = OptionButton.new()
	_league_field.accessibility_name = "League cap"
	_league_field.custom_minimum_size.y = 40
	_league_field.fit_to_longest_item = false
	hosting.add_child(_league_field)
	_palette.style_button(_league_field)
	for index in session.rules.data.arenas.size():
		_league_field.add_item(_league_caption(index))
	_league_field.select(_league_field.item_count - 1)
	_host_password = _field(hosting, "Password for a locked lobby", 64, true)
	_label(hosting, "Leave the password blank for an open lobby.", 15)
	_button(hosting, "Host", _host, true)
	_button(self, "Back", back.emit)
	_refresh_browser()

func _refresh_browser() -> void:
	if _view != -1 or not is_instance_valid(_lobby_list):
		return
	_refresh_button.text = "Refreshing…" if session.searching else "Refresh"
	var listings := {}
	for address in session.lobby_addresses():
		var lobby: Dictionary = session.lobbies[address]
		listings[address] = [lobby.name, lobby.get("host"), lobby.get("league"), lobby.locked, lobby.get("changed", false)]
	_lobby_status.text = "Searching for lobbies…" if session.searching else "No lobbies found."
	_lobby_status.visible = listings.is_empty()
	if not listings.has(_password_address) or not session.lobbies[_password_address].locked:
		_password_address = ""
		_join_password.clear()
		_password_row.hide()
	if listings == _listed_lobbies:
		return
	_listed_lobbies = listings
	for child in _lobby_list.get_children():
		if child != _lobby_status:
			_lobby_list.remove_child(child)
			child.queue_free()
	for address in listings:
		_lobby_row(address, session.lobbies[address])

func _lobby_row(address: String, lobby: Dictionary) -> void:
	var card := _palette.card(_lobby_list, 4)
	var header := HBoxContainer.new()
	card.add_child(header)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 2)
	header.add_child(details)
	var title := _label(details, lobby.name, 19)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.tooltip_text = lobby.name
	if lobby.get("changed", false):
		_label(details, "%s  ·  Certificate changed" % address, 14)
		_button(header, "Join", _join.bind(address)).disabled = true
		return
	var league := _label(details, _league_caption(lobby.league), 15)
	league.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var metadata := "Host: %s  ·  %s" % [lobby.host, address]
	if lobby.locked:
		metadata += "  ·  Locked"
	var host_details := _label(details, metadata, 14)
	host_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var join := _button(header, "Join", _join_lobby.bind(address), true)
	join.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	join.accessibility_name = "Join " + str(lobby.name)

func _league_caption(index: int) -> String:
	return "%s  ·  Lv. %d" % [session.rules.data.arenas[index].name, int(session.rules.data.rules.arena_caps[index])]

func _join_lobby(address: String) -> void:
	if not Match.short_text(player_name.strip_edges(), 24):
		show_error("Enter your gladiator name before joining.")
		_name.grab_focus()
		return
	if session.lobbies[address].locked:
		_join_password.clear()
		_password_address = address
		_join_password.placeholder_text = "Password for " + session.lobbies[address].name
		_password_row.show()
		_join_password.grab_focus()
	else:
		_join(address)

func _host() -> void:
	var title := _title_field.text.strip_edges()
	var password := _host_password.text
	_host_password.clear()
	session.host(title, player_name.strip_edges(), password, "", _league_field.selected)

func _join(address: String) -> void:
	if not session.lobbies.has(address):
		return
	if not Match.short_text(player_name.strip_edges(), 24):
		show_error("Enter your gladiator name before joining.")
		_name.grab_focus()
		return
	var password := _join_password.text if address == _password_address else ""
	_join_password.clear()
	_password_address = ""
	_password_row.hide()
	session.join(address, player_name.strip_edges(), password)

func _refresh_match(state: Dictionary) -> void:
	var waiting: bool = state.phase == Match.Phase.LOBBY
	var seconds := int(state.seconds)
	var opponent := int(1 - state.seat)
	_host_ip.visible = waiting
	if waiting:
		_clock.text = "Setup"
		_players.text = "Waiting for an opponent"
	else:
		_clock.text = ("Setup  ·  %d:%02d" % [seconds / 60, seconds % 60]
			if seconds > 0 else "Waiting for both players to load…")
		_players.text = "%s  ·  %s" % [state.names[opponent], "Ready" if state.ready[opponent] else "Preparing"]
	_refresh_setup_controls()

func _setup(state: Dictionary) -> void:
	_draft = state.build.duplicate(true)
	_clock = _label(self, "", 25)
	_label(self, _league_caption(session.rules.league), 16)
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
	var player := {"level": session.rules.level_cap, "stats": _draft.stats}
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
